pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.I18n
import Caelestia.Scheme
import qs.services
import qs.utils

// Syncs OpenRGB hardware lighting with the shell's colours. A single persistent Python bridge
// (novae-openrgb.py) speaks the OpenRGB SDK TCP protocol directly with no external Python
// packages, handles slow force-mode devices on a separate connection, and can optionally start a
// headless OpenRGB server when none is running.
//
// Nothing runs unless Service.qml has marked the plugin installed.
Singleton {
    id: root

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("novae-openrgb.py").toString().slice(7))

    // Driven by Service.qml while the plugin is installed
    property bool installed
    property bool idle

    // Bridge status
    // "disconnected" | "starting" | "connected" | "no_openrgb" | "error"
    property string state: "disconnected"
    property string statusMessage: ""
    property bool openrgbInstalled: true
    property bool managedServer: false
    property int protocolVersion: 0

    // Discovered OpenRGB devices, their latest output colours, and resolved active modes
    property var devices: []
    property var outputs: ({})
    property var activeModes: ({})

    // Device selected for DeviceCalibrationPage
    property string selectedDeviceKey: ""

    // Structured calibration data, persisted in ~/.config/caelestia/plugins/rgb-calibration.json
    // devices: { [deviceKey]: { gain: [r,g,b], gamma: [r,g,b], blackPoint: [r,g,b], mode, forceMode, skip, zones: { ... } } }
    // hueCorrections: [{ name, hueCenter, hueWidth, gain: [r,g,b] }]
    property var deviceConfigs: ({})
    property var hueCorrections: []

    // Live calibration preview override (set by DeviceCalibrationPage / CalibrationPage)
    property bool previewActive: false
    property color previewColor: "#ff0000"
    property bool previewApplyGlobal: true
    property string previewDeviceKey: ""

    // Last accepted theme colour (so album or preview filters can hold steady)
    property color activeThemeColor: Colours.palette.primaryPaletteKeyColour

    readonly property bool syncEnabled: root.installed && RgbSettings.values.enabled
    readonly property bool connected: root.state === "connected"
    readonly property bool effectiveBlackout: RgbSettings.values.blackout || (RgbSettings.values.blackoutOnLock && ShellState.sessionLocked) || (RgbSettings.values.blackoutOnIdle && root.idle)
    readonly property bool lightsOn: root.syncEnabled && !root.effectiveBlackout
    readonly property color targetColor: root.previewActive ? root.previewColor : (root.effectiveBlackout ? "#000000" : root.activeThemeColor)

    readonly property string defaultModeLabel: {
        const raw = (RgbSettings.values.defaultMode || "direct").trim();
        const found = root.allModes.find(m => m.id.toLowerCase() === raw.toLowerCase());
        if (found)
            return found.name;
        return raw ? raw.charAt(0).toUpperCase() + raw.slice(1) : Tr.tr("Direct");
    }

    // Union of lighting modes across all active devices, shared modes first
    readonly property var allModes: {
        const active = root.devices.filter(d => !root.deviceConfigFor(d.key).skip);
        const total = active.length;
        const map = {};
        for (const d of active) {
            const seen = {};
            for (const m of d.modes ?? []) {
                const low = m.toLowerCase();
                if (seen[low])
                    continue;
                seen[low] = true;
                if (!map[low])
                    map[low] = {
                        id: m,
                        name: m,
                        count: 0
                    };
                map[low].count += 1;
            }
        }
        const priority = name => {
            const low = name.toLowerCase();
            if (low === "direct")
                return 0;
            if (low === "static")
                return 1;
            return 2;
        };
        return Object.values(map).sort((a, b) => {
            if (b.count !== a.count)
                return b.count - a.count;
            const pa = priority(a.name);
            const pb = priority(b.name);
            if (pa !== pb)
                return pa - pb;
            return a.name.localeCompare(b.name);
        }).map(e => ({
                id: e.id,
                name: e.name,
                count: e.count,
                total: total,
                label: total > 1 ? (e.count === total ? Tr.tr("%1 (all devices)").arg(e.name) : Tr.tr("%1 (%2 of %3 devices)").arg(e.name).arg(e.count).arg(total)) : e.name
            }));
    }

    readonly property var colorSources: [
        {
            id: "primaryPaletteKeyColour",
            name: Tr.tr("Wallpaper accent"),
            desc: Tr.tr("Key colour extracted from the wallpaper")
        },
        {
            id: "primary",
            name: Tr.tr("Primary"),
            desc: Tr.tr("Main UI accent colour")
        },
        {
            id: "secondary",
            name: Tr.tr("Secondary"),
            desc: Tr.tr("Muted complementary accent")
        },
        {
            id: "tertiary",
            name: Tr.tr("Tertiary"),
            desc: Tr.tr("Contrasting highlight colour")
        },
        {
            id: "primaryContainer",
            name: Tr.tr("Primary container"),
            desc: Tr.tr("Deeper surface accent tone")
        },
        {
            id: "inversePrimary",
            name: Tr.tr("Inverse primary"),
            desc: Tr.tr("Opposite-mode primary accent")
        },
        {
            id: "custom",
            name: Tr.tr("Custom colour"),
            desc: Tr.tr("Fixed colour chosen manually")
        }
    ]

    function hexOf(c: color): string {
        const r = Math.max(0, Math.min(255, Math.round(c.r * 255)));
        const g = Math.max(0, Math.min(255, Math.round(c.g * 255)));
        const b = Math.max(0, Math.min(255, Math.round(c.b * 255)));
        const hex = n => n.toString(16).padStart(2, "0");
        return `#${hex(r)}${hex(g)}${hex(b)}`;
    }

    function resolvePaletteColor(): color {
        const src = RgbSettings.values.colorSource;
        if (src === "custom")
            return RgbSettings.values.customColor || "#ce93d8";
        const c = Colours.palette[src];
        return c !== undefined ? c : Colours.palette.primaryPaletteKeyColour;
    }

    function updateThemeColor(force: bool): void {
        if (!force) {
            if (!RgbSettings.values.followPreview && !Colours.committed)
                return;
            if (!RgbSettings.values.followAlbum && Colours.albumActive)
                return;
        }
        root.activeThemeColor = root.resolvePaletteColor();
    }

    function toggleBlackout(): void {
        if (!RgbSettings.values.enabled) {
            RgbSettings.values.enabled = true;
            RgbSettings.values.blackout = false;
        } else {
            RgbSettings.values.blackout = !RgbSettings.values.blackout;
        }
    }

    function startPreview(c: color, applyGlobal: bool, deviceKey: string): void {
        root.previewColor = c;
        root.previewApplyGlobal = applyGlobal;
        root.previewDeviceKey = deviceKey;
        root.previewActive = true;
        colorTimer.restart();
    }

    function stopPreview(): void {
        if (!root.previewActive)
            return;
        root.previewActive = false;
        root.previewApplyGlobal = true;
        root.previewDeviceKey = "";
        colorTimer.restart();
    }

    function deviceConfigFor(key: string): var {
        const raw = root.deviceConfigs[key] ?? {};
        return {
            gain: Array.isArray(raw.gain) && raw.gain.length === 3 ? raw.gain.slice() : [1.0, 1.0, 1.0],
            gamma: Array.isArray(raw.gamma) && raw.gamma.length === 3 ? raw.gamma.slice() : [1.0, 1.0, 1.0],
            blackPoint: Array.isArray(raw.blackPoint) && raw.blackPoint.length === 3 ? raw.blackPoint.slice() : [0.0, 0.0, 0.0],
            mode: typeof raw.mode === "string" ? raw.mode : "",
            forceMode: raw.forceMode === true,
            skip: raw.skip === true,
            zones: raw.zones && typeof raw.zones === "object" ? Object.assign({}, raw.zones) : {}
        };
    }

    function zoneConfigFor(deviceKey: string, zoneName: string): var {
        const dc = root.deviceConfigs[deviceKey] ?? {};
        const raw = dc.zones?.[zoneName] ?? {};
        return {
            gain: Array.isArray(raw.gain) && raw.gain.length === 3 ? raw.gain.slice() : [1.0, 1.0, 1.0],
            gamma: Array.isArray(raw.gamma) && raw.gamma.length === 3 ? raw.gamma.slice() : [1.0, 1.0, 1.0],
            blackPoint: Array.isArray(raw.blackPoint) && raw.blackPoint.length === 3 ? raw.blackPoint.slice() : [0.0, 0.0, 0.0],
            skip: raw.skip === true
        };
    }

    function setDeviceField(key: string, field: string, value: var): void {
        const next = Object.assign({}, root.deviceConfigs);
        const dc = root.deviceConfigFor(key);
        dc[field] = value;
        next[key] = dc;
        root.deviceConfigs = next;
        root.persistCalibration();
        configTimer.restart();
    }

    function setDeviceChannel(key: string, field: string, channel: int, value: real): void {
        const dc = root.deviceConfigFor(key);
        const arr = dc[field].slice();
        arr[channel] = Math.round(value * 1000) / 1000;
        root.setDeviceField(key, field, arr);
    }

    function setZoneField(deviceKey: string, zoneName: string, field: string, value: var): void {
        const dc = root.deviceConfigFor(deviceKey);
        const zones = Object.assign({}, dc.zones);
        const zc = root.zoneConfigFor(deviceKey, zoneName);
        zc[field] = value;
        zones[zoneName] = zc;
        root.setDeviceField(deviceKey, "zones", zones);
    }

    function setZoneChannel(deviceKey: string, zoneName: string, field: string, channel: int, value: real): void {
        const zc = root.zoneConfigFor(deviceKey, zoneName);
        const arr = zc[field].slice();
        arr[channel] = Math.round(value * 1000) / 1000;
        root.setZoneField(deviceKey, zoneName, field, arr);
    }

    function resetZone(deviceKey: string, zoneName: string): void {
        const dc = root.deviceConfigFor(deviceKey);
        const zones = Object.assign({}, dc.zones);
        delete zones[zoneName];
        root.setDeviceField(deviceKey, "zones", zones);
    }

    function resetDevice(key: string): void {
        const next = Object.assign({}, root.deviceConfigs);
        delete next[key];
        root.deviceConfigs = next;
        root.persistCalibration();
        configTimer.restart();
    }

    function resetGlobal(): void {
        const v = RgbSettings.values;
        v.brightness = 1.0;
        v.saturation = 1.5;
        v.gamma = 1.0;
        v.colorTemperature = 6500;
        v.gainR = 1.0;
        v.gainG = 1.0;
        v.gainB = 1.0;
        configTimer.restart();
    }

    function setGlobalMode(modeName: string, clearOverrides: bool): void {
        RgbSettings.values.defaultMode = modeName || "direct";
        if (clearOverrides) {
            const next = Object.assign({}, root.deviceConfigs);
            let changed = false;
            for (const key in next) {
                if (next[key]?.mode) {
                    const copy = Object.assign({}, next[key]);
                    copy.mode = "";
                    next[key] = copy;
                    changed = true;
                }
            }
            if (changed) {
                root.deviceConfigs = next;
                root.persistCalibration();
            }
        }
        configTimer.restart();
    }

    function addHueCorrection(hueFraction: real): void {
        const deg = Math.round(((hueFraction % 1) + 1) % 1 * 360);
        const next = root.hueCorrections.slice();
        next.push({
            name: Tr.tr("Hue %1°").arg(deg),
            hueCenter: Math.round(((hueFraction % 1) + 1) % 1 * 10000) / 10000,
            hueWidth: 0.1,
            gain: [1.0, 1.0, 1.0]
        });
        root.hueCorrections = next;
        root.persistCalibration();
        configTimer.restart();
    }

    function updateHueCorrection(index: int, patch: var): void {
        if (index < 0 || index >= root.hueCorrections.length)
            return;
        const next = root.hueCorrections.slice();
        next[index] = Object.assign({}, next[index], patch);
        root.hueCorrections = next;
        root.persistCalibration();
        configTimer.restart();
    }

    function removeHueCorrection(index: int): void {
        if (index < 0 || index >= root.hueCorrections.length)
            return;
        const next = root.hueCorrections.slice();
        next.splice(index, 1);
        root.hueCorrections = next;
        root.persistCalibration();
        configTimer.restart();
    }

    function persistCalibration(): void {
        saveCalibrationTimer.restart();
    }

    function send(payload: var): void {
        if (!bridge.running)
            return;
        bridge.write(`${JSON.stringify(payload)}\n`);
    }

    function sendConfig(): void {
        const v = RgbSettings.values;
        root.send({
            cmd: "config",
            host: v.host,
            port: v.port,
            autoStart: v.autoStart,
            enabled: root.syncEnabled,
            global: {
                brightness: v.brightness,
                saturation: v.saturation,
                gamma: v.gamma,
                colorTemperature: v.colorTemperature,
                gain: [v.gainR, v.gainG, v.gainB],
                mode: v.defaultMode
            },
            devices: root.deviceConfigs,
            hueCorrections: root.hueCorrections
        });
    }

    function sendColor(): void {
        root.send({
            cmd: "color",
            hex: root.hexOf(root.targetColor),
            applyGlobal: root.previewActive ? root.previewApplyGlobal : true,
            deviceKey: root.previewActive ? root.previewDeviceKey : ""
        });
    }

    function rescan(): void {
        root.send({
            cmd: "rescan"
        });
    }

    function reconnect(): void {
        root.send({
            cmd: "reconnect"
        });
    }

    function startServer(): void {
        root.send({
            cmd: "start_server"
        });
    }

    function handleEvent(line: string): void {
        let msg = null;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (!msg || typeof msg !== "object")
            return;

        if (msg.event === "status") {
            root.state = msg.state ?? "disconnected";
            root.statusMessage = msg.message ?? "";
            root.openrgbInstalled = msg.openrgbInstalled !== false;
            root.managedServer = msg.managedServer === true;
            root.protocolVersion = Number(msg.protocolVersion) || 0;
        } else if (msg.event === "devices") {
            root.devices = Array.isArray(msg.devices) ? msg.devices : [];
        } else if (msg.event === "applied") {
            root.outputs = msg.outputs && typeof msg.outputs === "object" ? msg.outputs : {};
            root.activeModes = msg.activeModes && typeof msg.activeModes === "object" ? msg.activeModes : {};
        }
    }

    function deviceIcon(type: string): string {
        const icons = {
            Motherboard: "developer_board",
            DRAM: "memory",
            GPU: "memory_alt",
            Cooler: "mode_fan",
            "LED Strip": "linear_scale",
            Keyboard: "keyboard",
            Mouse: "mouse",
            "Mouse Mat": "crop_landscape",
            Headset: "headphones",
            "Headset Stand": "headphones",
            Gamepad: "sports_esports",
            Light: "lightbulb",
            Speaker: "speaker",
            Case: "computer",
            Microphone: "mic",
            Laptop: "laptop"
        };
        return icons[type] ?? "lightbulb";
    }

    onInstalledChanged: {
        if (root.installed) {
            root.updateThemeColor(true);
            bridge.running = true;
        } else {
            restartTimer.stop();
            if (bridge.running)
                root.send({
                    cmd: "quit"
                });
            bridge.running = false;
            root.state = "disconnected";
            root.devices = [];
            root.outputs = {};
            root.activeModes = {};
        }
    }

    onSyncEnabledChanged: configTimer.restart()
    onTargetColorChanged: colorTimer.restart()

    Component.onCompleted: root.updateThemeColor(true)

    Connections {
        function onChanged(): void {
            root.updateThemeColor(false);
        }

        target: Colours.palette
    }

    Connections {
        function onCommittedChanged(): void {
            if (Colours.committed)
                root.updateThemeColor(false);
        }

        function onAlbumActiveChanged(): void {
            root.updateThemeColor(false);
        }

        target: Colours
    }

    Connections {
        function onColorSourceChanged(): void {
            root.updateThemeColor(true);
        }

        function onCustomColorChanged(): void {
            root.updateThemeColor(true);
        }

        function onFollowAlbumChanged(): void {
            root.updateThemeColor(true);
        }

        function onFollowPreviewChanged(): void {
            root.updateThemeColor(false);
        }

        function onHostChanged(): void {
            configTimer.restart();
        }

        function onPortChanged(): void {
            configTimer.restart();
        }

        function onAutoStartChanged(): void {
            configTimer.restart();
        }

        function onBrightnessChanged(): void {
            configTimer.restart();
        }

        function onSaturationChanged(): void {
            configTimer.restart();
        }

        function onGammaChanged(): void {
            configTimer.restart();
        }

        function onColorTemperatureChanged(): void {
            configTimer.restart();
        }

        function onGainRChanged(): void {
            configTimer.restart();
        }

        function onGainGChanged(): void {
            configTimer.restart();
        }

        function onGainBChanged(): void {
            configTimer.restart();
        }

        function onDefaultModeChanged(): void {
            configTimer.restart();
        }

        target: RgbSettings.values
    }

    // Persistent calibration data (devices, zones, hue corrections)
    FileView {
        id: calibrationFile

        path: `${Paths.config}/plugins/rgb-calibration.json`
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (data.devices && typeof data.devices === "object")
                    root.deviceConfigs = data.devices;
                if (Array.isArray(data.hueCorrections))
                    root.hueCorrections = data.hueCorrections;
                configTimer.restart();
            } catch (e) {
                // First run or unreadable: defaults stand
            }
        }
    }

    Timer {
        id: saveCalibrationTimer

        interval: 400
        onTriggered: {
            calibrationFile.setText(JSON.stringify({
                devices: root.deviceConfigs,
                hueCorrections: root.hueCorrections
            }, null, 2));
        }
    }

    Timer {
        id: configTimer

        interval: 25
        onTriggered: root.sendConfig()
    }

    Timer {
        id: colorTimer

        interval: 25
        onTriggered: root.sendColor()
    }

    Process {
        id: bridge

        stdinEnabled: true
        command: ["python3", root.script]

        stdout: SplitParser {
            onRead: line => root.handleEvent(line)
        }

        onStarted: {
            root.sendConfig();
            root.sendColor();
        }

        onExited: {
            root.state = "disconnected";
            if (root.installed)
                restartTimer.start();
        }
    }

    Timer {
        id: restartTimer

        interval: 5000
        onTriggered: {
            if (root.installed)
                bridge.running = true;
        }
    }
}
