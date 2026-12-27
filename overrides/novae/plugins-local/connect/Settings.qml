import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.modules.nexus.common

// Status and settings shown on the plugin's page in Nexus → Plugins
ColumnLayout {
    id: root

    readonly property string headline: {
        if (Connect.appChecked && !Connect.appInstalled && !ConnectSettings.values.appCommand.trim())
            return Tr.tr("Caelestia Connect not found");
        if (!Connect.running)
            return Tr.tr("Daemon not running");
        if (Connect.connected.length > 0) {
            const n = Connect.connected.length;
            return n === 1 ? Tr.tr("Connected · %1").arg(Connect.connected[0].name) : Tr.tr("Connected · %1 devices").arg(n);
        }
        if (Connect.paired.length > 0)
            return Tr.tr("Daemon running · No devices in reach");
        return Tr.tr("Daemon running · No paired devices");
    }

    readonly property string explanation: {
        if (Connect.appChecked && !Connect.appInstalled && !ConnectSettings.values.appCommand.trim())
            return Tr.tr("Install the standalone caelestia-connect package, or set a custom binary path below.");
        if (!Connect.running)
            return Tr.tr("Start caelestia-connectd.service to connect to your paired devices. Make sure the Phone integration (kdeconnectd) plugin is not running at the same time.");
        if (Connect.connected.length > 0)
            return Tr.tr("Hover the taskbar icon for quick actions, or click it to open the Caelestia Connect app.");
        if (Connect.paired.length > 0)
            return Tr.tr("Waiting for a paired device to come online on Wi-Fi or Bluetooth.");
        return Tr.tr("Open Caelestia Connect to pair your phone with the KDE Connect app.");
    }

    readonly property color statusColour: {
        if (Connect.appChecked && !Connect.appInstalled && !ConnectSettings.values.appCommand.trim())
            return Colours.palette.error;
        if (!Connect.running)
            return Colours.palette.error;
        if (Connect.connected.length > 0)
            return Colours.palette.tertiary;
        return Colours.palette.primary;
    }

    readonly property string statusIcon: {
        if (Connect.appChecked && !Connect.appInstalled && !ConnectSettings.values.appCommand.trim())
            return "error";
        if (!Connect.running)
            return "phonelink_off";
        if (Connect.connected.length > 0)
            return "check_circle";
        return "phonelink";
    }

    spacing: Tokens.spacing.extraSmall / 2

    SectionHeader {
        text: Tr.tr("Status")
    }

    PluginStatus {
        first: true
        last: false
        icon: root.statusIcon
        colour: root.statusColour
        headline: root.headline
        text: root.explanation
    }

    RowButton {
        visible: !Connect.running && (Connect.appInstalled || ConnectSettings.values.appCommand.trim() !== "")
        icon: "play_arrow"
        text: Tr.tr("Start service")
        subtext: Tr.tr("Start caelestia-connectd.service via systemd")
        onClicked: Connect.startService()
    }

    RowButton {
        last: true
        icon: "open_in_new"
        text: Tr.tr("Open Caelestia Connect")
        subtext: Connect.effectiveAppCommand
        disabled: Connect.appChecked && !Connect.appInstalled && ConnectSettings.values.appCommand.trim() === ""
        onClicked: Connect.openApp([])
    }

    SectionHeader {
        text: Tr.tr("Settings")
    }

    ToggleRow {
        first: true
        text: Tr.tr("Auto-start daemon")
        subtext: Tr.tr("Start caelestia-connectd.service automatically if it is not running")
        checked: ConnectSettings.values.autoStartDaemon
        onToggled: ConnectSettings.values.autoStartDaemon = checked
    }

    ToggleRow {
        text: Tr.tr("Always show taskbar icon")
        subtext: Tr.tr("Keep the icon visible even when no devices are paired or the daemon is stopped")
        checked: ConnectSettings.values.showWhenEmpty
        onToggled: ConnectSettings.values.showWhenEmpty = checked
    }

    TextFieldRow {
        last: true
        label: Tr.tr("App binary override")
        subtext: Tr.tr("Leave empty to auto-detect caelestia-connect from PATH")
        placeholderText: Connect.resolvedAppPath
        value: ConnectSettings.values.appCommand
        onEditingFinished: value => ConnectSettings.values.appCommand = value.trim()
    }
}
