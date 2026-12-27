pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live bridge to the standalone caelestia-connectd daemon over its Unix IPC socket.
// Nothing runs unless Service.qml has marked the plugin installed.
Singleton {
    id: root

    // Driven by Service.qml while the plugin is installed
    property bool installed: false

    // Detected standalone caelestia-connect binary (prefers PATH / /usr/bin, falls back to ~/.local/bin)
    property bool appChecked: false
    property bool appInstalled: true
    property string resolvedAppPath: "caelestia-connect"

    property var state: ({})
    readonly property bool running: socket.connected && state.devices !== undefined
    readonly property var devices: state.devices ?? []
    readonly property var paired: devices.filter(d => d.paired)
    readonly property var connected: devices.filter(d => d.paired && d.reachable)
    // sameHost: another KDE Connect program running on this computer
    readonly property var available: devices.filter(d => !d.paired && d.reachable && !d.sameHost)
    readonly property var pairRequests: devices.filter(d => d.pairState === "requestedByPeer")
    readonly property var primary: connected[0] ?? paired[0] ?? null
    readonly property var transfers: (state.transfers ?? []).filter(t => t.state === "pending" || t.state === "running")
    readonly property bool busy: pairRequests.length > 0 || transfers.length > 0
    readonly property bool urgent: running && pairRequests.length > 0

    // Aggregate transfer progress in [0, 1], or -1 when total size is unknown
    readonly property real transferProgress: {
        if (transfers.length === 0)
            return -1;
        let done = 0;
        let total = 0;
        for (const t of transfers) {
            if ((t.total ?? 0) > 0) {
                done += t.bytes ?? 0;
                total += t.total;
            }
        }
        return total > 0 ? Math.max(0, Math.min(1, done / total)) : -1;
    }

    readonly property bool hasLowBattery: {
        const d = primary;
        if (!d?.reachable)
            return false;
        const charge = battery(d);
        return charge >= 0 && charge <= 15 && !charging(d);
    }

    // Shown once a device is paired or requests pairing, or always when showWhenEmpty is enabled
    readonly property bool shown: root.installed && (ConnectSettings.values.showWhenEmpty || (running && (paired.length > 0 || pairRequests.length > 0)))

    readonly property string effectiveAppCommand: {
        const custom = (ConnectSettings.values.appCommand ?? "").trim();
        return custom || root.resolvedAppPath || "caelestia-connect";
    }

    readonly property string socketPath: `${Quickshell.env("XDG_RUNTIME_DIR")}/caelestia-connect/ipc.sock`

    property int _nextId: 1
    property var _callbacks: ({})
    property bool _startRequested: false

    onInstalledChanged: {
        if (installed) {
            _startRequested = false;
            checkApp();
            socket.connected = true;
        } else {
            socket.connected = false;
            state = {};
            _callbacks = {};
        }
    }

    function checkApp(): void {
        if (!detectProc.running)
            detectProc.running = true;
    }

    function startService(): void {
        Quickshell.execDetached(["systemctl", "--user", "start", "caelestia-connectd.service"]);
    }

    function call(method: string, params: var, callback: var): void {
        if (!socket.connected)
            return;
        const id = _nextId++;
        if (callback)
            _callbacks[id] = callback;
        socket.write(JSON.stringify({
            id: id,
            method: method,
            params: params ?? {}
        }) + "\n");
        socket.flush();
    }

    function plugin(device: string, pluginId: string, action: string, args: var, callback: var): void {
        call("device.call", {
            device: device,
            plugin: pluginId,
            action: action,
            args: args ?? {}
        }, callback);
    }

    function loaded(device: var, pluginId: string): bool {
        return device?.plugins?.some(p => p.id === pluginId && p.loaded) ?? false;
    }

    function battery(device: var): int {
        return device?.state?.battery?.charge ?? -1;
    }

    function charging(device: var): bool {
        return device?.state?.battery?.charging ?? false;
    }

    function signal(device: var): int {
        return device?.state?.connectivity_report?.strength ?? -1;
    }

    function deviceIcon(device: var): string {
        switch (device?.type) {
        case "tablet":
            return "tablet_android";
        case "tv":
            return "tv";
        case "laptop":
            return "laptop";
        case "desktop":
            return "desktop_windows";
        default:
            return "smartphone";
        }
    }

    function batteryIcon(charge: int, isCharging: bool): string {
        if (charge < 0)
            return "battery_unknown";
        if (isCharging)
            return "battery_charging_full";
        if (charge >= 95)
            return "battery_full";
        return `battery_${Math.max(0, Math.min(6, Math.floor(charge * 7 / 100)))}_bar`;
    }

    function signalIcon(strength: int): string {
        if (strength < 0)
            return "signal_cellular_off";
        return `signal_cellular_${Math.max(0, Math.min(4, strength))}_bar`;
    }

    function openApp(args: list<string>): void {
        Quickshell.execDetached([effectiveAppCommand, ...(args ?? [])]);
    }

    function refresh(): void {
        call("refresh", {}, null);
    }

    function pair(id: string): void {
        call("device.pair", {
            device: id
        }, null);
    }

    function accept(id: string): void {
        call("device.accept", {
            device: id
        }, null);
    }

    function reject(id: string): void {
        call("device.reject", {
            device: id
        }, null);
    }

    function ping(id: string): void {
        plugin(id, "ping", "ping", {}, null);
    }

    function ring(id: string): void {
        plugin(id, "findmyphone", "ring", {}, null);
    }

    function sendClipboard(id: string): void {
        plugin(id, "clipboard", "send_clipboard", {}, null);
    }

    function browse(id: string): void {
        plugin(id, "sftp", "browse", {}, null);
    }

    function sendFiles(id: string): void {
        openApp(["--device", id, "--pick-files"]);
    }

    function media(id: string, action: string): void {
        plugin(id, "mprisremote", "media_action", {
            action: action
        }, null);
    }

    function _handle(line: string): void {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (msg.event === "state") {
            root.state = msg.data;
        } else if (msg.id !== undefined) {
            if (msg.id === 0 && msg.result)
                root.state = msg.result;
            const cb = _callbacks[msg.id];
            if (cb) {
                delete _callbacks[msg.id];
                cb(msg.result, msg.error);
            }
        }
    }

    Process {
        id: detectProc

        // Prefer system PATH (/usr/bin/caelestia-connect from PKGBUILD), falling back to ~/.local/bin
        command: ["sh", "-c", "command -v caelestia-connect 2>/dev/null || { [ -x \"$HOME/.local/bin/caelestia-connect\" ] && printf '%s\\n' \"$HOME/.local/bin/caelestia-connect\"; }"]

        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.trim();
                root.appChecked = true;
                root.appInstalled = found !== "";
                root.resolvedAppPath = found || "caelestia-connect";
            }
        }
    }

    Socket {
        id: socket

        path: root.socketPath
        connected: false

        Component.onCompleted: {
            if (root.installed)
                connected = true;
        }

        onConnectedChanged: {
            if (connected) {
                socket.write(JSON.stringify({
                    id: 0,
                    method: "subscribe",
                    params: {}
                }) + "\n");
                socket.flush();
            } else {
                root.state = {};
                root._callbacks = {};
            }
        }

        parser: SplitParser {
            onRead: data => root._handle(data)
        }
    }

    Timer {
        // Reconnect when the daemon (re)starts. Optionally starts the user service once per session
        // in case Hyprland did not activate graphical-session.target.
        interval: 3000
        repeat: true
        running: root.installed && !socket.connected
        onTriggered: {
            if (ConnectSettings.values.autoStartDaemon && !root._startRequested && root.appInstalled) {
                root._startRequested = true;
                root.startService();
            }
            socket.connected = false;
            socket.connected = true;
        }
    }
}
