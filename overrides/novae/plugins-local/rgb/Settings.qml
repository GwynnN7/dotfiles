import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.modules.nexus.common

// Compact status and toggles shown on the plugin's store page. Full controls, device calibration
// and global colour tuning live on the Devices → RGB lighting page in settings.
ColumnLayout {
    id: root

    readonly property string headline: {
        if (!RgbSettings.values.enabled)
            return Tr.tr("Paused");
        if (RgbSync.state === "connected") {
            const n = RgbSync.devices.length;
            return n === 1 ? Tr.tr("Connected · 1 device") : Tr.tr("Connected · %1 devices").arg(n);
        }
        if (RgbSync.state === "starting")
            return Tr.tr("Starting OpenRGB…");
        if (RgbSync.state === "no_openrgb")
            return Tr.tr("OpenRGB not found");
        return Tr.tr("Disconnected");
    }

    readonly property string explanation: {
        if (!RgbSettings.values.enabled)
            return Tr.tr("RGB syncing is switched off. Turn it on below or from Settings → Devices → RGB lighting.");
        if (RgbSync.state === "connected")
            return Tr.tr("Configure colour source, calibration and individual devices in Settings → Devices → RGB lighting.");
        if (RgbSync.state === "starting")
            return Tr.tr("Launching headless OpenRGB SDK server and scanning hardware.");
        if (RgbSync.state === "no_openrgb")
            return Tr.tr("Install OpenRGB to sync hardware lighting. For motherboard or RAM LEDs, ensure i2c permissions and kernel parameters are configured.");
        return RgbSync.statusMessage || Tr.tr("Start OpenRGB with its SDK server enabled, or turn on auto-start below.");
    }

    readonly property color statusColour: {
        if (!RgbSettings.values.enabled)
            return Colours.palette.outline;
        if (RgbSync.state === "connected")
            return Colours.palette.tertiary;
        if (RgbSync.state === "starting")
            return Colours.palette.primary;
        return Colours.palette.error;
    }

    readonly property string statusIcon: {
        if (!RgbSettings.values.enabled)
            return "pause_circle";
        if (RgbSync.state === "connected")
            return "check_circle";
        if (RgbSync.state === "starting")
            return "progress_activity";
        return "error";
    }

    spacing: Tokens.spacing.extraSmall / 2

    SectionHeader {
        text: Tr.tr("Status")
    }

    PluginStatus {
        first: true
        last: true
        icon: root.statusIcon
        colour: root.statusColour
        headline: root.headline
        text: root.explanation
    }

    SectionHeader {
        text: Tr.tr("Settings")
    }

    ToggleRow {
        first: true
        text: Tr.tr("Sync RGB lighting")
        subtext: Tr.tr("Keep OpenRGB devices matched to the shell's colours")
        checked: RgbSettings.values.enabled
        onToggled: RgbSettings.values.enabled = checked
    }

    ToggleRow {
        last: true
        text: Tr.tr("Auto-start OpenRGB server")
        subtext: Tr.tr("Run headless openrgb server automatically when no SDK server is reachable")
        checked: RgbSettings.values.autoStart
        onToggled: RgbSettings.values.autoStart = checked
    }
}
