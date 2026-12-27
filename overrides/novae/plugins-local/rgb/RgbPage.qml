pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.modules.nexus
import qs.modules.nexus.common

// Main settings page (Settings → Devices → RGB lighting): connection status, live output colour,
// source & session behaviour, discovered OpenRGB devices, global colour pipeline and server options.
PageBase {
    id: root

    readonly property bool isCustom: RgbSettings.values.colorSource === "custom"
    readonly property string sourceLabel: {
        const found = RgbSync.colorSources.find(s => s.id === RgbSettings.values.colorSource);
        return found ? found.name : RgbSettings.values.colorSource;
    }

    readonly property Component sourceItemComp: Component {
        MenuItem {}
    }

    readonly property list<MenuItem> sourceItems: RgbSync.colorSources.map(s => root.sourceItemComp.createObject(root, {
            text: s.name,
            icon: s.id === "custom" ? "colorize" : "palette",
            value: s.id
        }))

    readonly property string statusHeadline: {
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

    readonly property string statusExplanation: {
        if (!RgbSettings.values.enabled)
            return Tr.tr("RGB syncing is paused. Switch it back on below to resume.");
        if (RgbSync.state === "connected") {
            const via = RgbSync.managedServer ? Tr.tr("Automatically started headless OpenRGB server (SDK v%1).").arg(RgbSync.protocolVersion) : Tr.tr("Connected to OpenRGB at %1:%2 (SDK v%3).").arg(RgbSettings.values.host).arg(RgbSettings.values.port).arg(RgbSync.protocolVersion);
            return RgbSync.effectiveBlackout ? `${via} ${Tr.tr("Lights are currently turned off.")}` : via;
        }
        if (RgbSync.state === "starting")
            return Tr.tr("Launching headless openrgb server and probing controllers.");
        if (RgbSync.state === "no_openrgb")
            return Tr.tr("Install OpenRGB to sync hardware lighting. Motherboard and RAM LEDs may also need i2c-dev permissions or acpi_enforce_resources=lax.");
        return RgbSync.statusMessage || Tr.tr("Start OpenRGB with its SDK server enabled, or enable auto-start below.");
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

    function openDevice(key: string): void {
        RgbSync.selectedDeviceKey = key;
        root.nState.openSubPage(1);
    }

    title: Tr.tr("RGB lighting")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Status & live output preview
        SectionHeader {
            first: true
            text: Tr.tr("Status")
        }

        PluginStatus {
            first: true
            icon: root.statusIcon
            colour: root.statusColour
            headline: root.statusHeadline
            text: root.statusExplanation
        }

        ConnectedRect {
            last: true
            Layout.fillWidth: true
            implicitHeight: liveRow.implicitHeight + Tokens.padding.large * 2

            RowLayout {
                id: liveRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.large
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledRect {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: Tokens.rounding.full
                    color: RgbSync.targetColor
                    border.width: 2
                    border.color: Colours.palette.outlineVariant

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: RgbSync.effectiveBlackout
                        text: "power_settings_new"
                        color: Colours.on(RgbSync.targetColor)
                        fontStyle: Tokens.font.icon.small
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: RgbSync.effectiveBlackout ? Tr.tr("Lights off") : root.sourceLabel
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: RgbSync.hexOf(RgbSync.targetColor).toUpperCase()
                        color: Colours.palette.outline
                        font: Tokens.font.mono.small
                        elide: Text.ElideRight
                    }
                }

                TextButton {
                    text: RgbSync.lightsOn ? Tr.tr("Turn off") : Tr.tr("Turn on")
                    type: RgbSync.lightsOn ? TextButton.Tonal : TextButton.Filled
                    onClicked: RgbSync.toggleBlackout()
                }

                TextButton {
                    text: Tr.tr("Calibrate")
                    type: TextButton.Tonal
                    disabled: !RgbSync.connected
                    onClicked: root.nState.openSubPage(2)
                }
            }
        }

        // Source & behaviour
        SectionHeader {
            text: Tr.tr("Colour and behaviour")
        }

        ToggleRow {
            // SEARCH: rgb sync enable lighting
            first: true
            text: Tr.tr("Sync RGB lighting")
            subtext: Tr.tr("Push colour updates to OpenRGB devices automatically")
            checked: RgbSettings.values.enabled
            onToggled: RgbSettings.values.enabled = checked
        }

        SelectRow {
            // SEARCH: rgb colour color source accent primary secondary tertiary custom
            label: Tr.tr("Colour source")
            subtext: Tr.tr("Which shell palette role or custom colour drives the LEDs")
            menuItems: root.sourceItems
            active: root.sourceItems.find(item => item.value === RgbSettings.values.colorSource) ?? root.sourceItems[0]
            onSelected: item => RgbSettings.values.colorSource = item.value
        }

        TextFieldRow {
            visible: root.isCustom
            label: Tr.tr("Custom hex colour")
            subtext: Tr.tr("Six-digit hex value such as #ce93d8")
            smallField: true
            value: RgbSettings.values.customColor
            placeholderText: "#ce93d8"
            onEditingFinished: v => {
                const s = v.trim();
                if (/^#?[0-9a-fA-F]{6}$/.test(s))
                    RgbSettings.values.customColor = s.startsWith("#") ? s.toLowerCase() : `#${s.toLowerCase()}`;
            }
        }

        SliderRow {
            visible: root.isCustom
            icon: "palette"
            label: Tr.tr("Custom hue")
            valueLabel: `${Math.round(Math.max(0, Qt.color(RgbSettings.values.customColor).hsvHue) * 360)}°`
            from: 0
            to: 1
            stepSize: 0.01
            value: Math.max(0, Qt.color(RgbSettings.values.customColor).hsvHue)
            onMoved: v => {
                const c = Qt.color(RgbSettings.values.customColor);
                const s = c.hsvSaturation > 0.02 ? c.hsvSaturation : 0.8;
                const val = c.hsvValue > 0.05 ? c.hsvValue : 1.0;
                RgbSettings.values.customColor = RgbSync.hexOf(Qt.hsva(v, s, val, 1.0));
            }
        }

        SliderRow {
            visible: root.isCustom
            icon: "gradient"
            label: Tr.tr("Custom saturation")
            valueLabel: `${Math.round(Qt.color(RgbSettings.values.customColor).hsvSaturation * 100)}%`
            from: 0
            to: 1
            stepSize: 0.05
            value: Qt.color(RgbSettings.values.customColor).hsvSaturation
            onMoved: v => {
                const c = Qt.color(RgbSettings.values.customColor);
                const h = c.hsvHue >= 0 ? c.hsvHue : 0;
                const val = c.hsvValue > 0.05 ? c.hsvValue : 1.0;
                RgbSettings.values.customColor = RgbSync.hexOf(Qt.hsva(h, v, val, 1.0));
            }
        }

        ToggleRow {
            visible: !root.isCustom
            text: Tr.tr("Follow album art")
            subtext: Tr.tr("Match playing music cover art when 'Use colours from album art' is enabled")
            checked: RgbSettings.values.followAlbum
            onToggled: RgbSettings.values.followAlbum = checked
        }

        ToggleRow {
            visible: !root.isCustom
            text: Tr.tr("Follow wallpaper previews")
            subtext: Tr.tr("Update LEDs live while browsing wallpapers before applying")
            checked: RgbSettings.values.followPreview
            onToggled: RgbSettings.values.followPreview = checked
        }

        ToggleRow {
            text: Tr.tr("Turn off when locked")
            subtext: Tr.tr("Black out LEDs while the session is locked")
            checked: RgbSettings.values.blackoutOnLock
            onToggled: RgbSettings.values.blackoutOnLock = checked
        }

        ToggleRow {
            last: !RgbSettings.values.blackoutOnIdle && RgbSync.allModes.length === 0
            text: Tr.tr("Turn off when idle")
            subtext: Tr.tr("Black out LEDs after no input for the chosen timeout")
            checked: RgbSettings.values.blackoutOnIdle
            onToggled: RgbSettings.values.blackoutOnIdle = checked
        }

        SliderRow {
            visible: RgbSettings.values.blackoutOnIdle
            last: RgbSync.allModes.length === 0
            icon: "timer"
            label: Tr.tr("Idle timeout")
            valueLabel: {
                const s = RgbSettings.values.idleTimeout;
                if (s < 60)
                    return Tr.tr("%1 s").arg(s);
                const mins = Math.floor(s / 60);
                const rem = s % 60;
                return rem > 0 ? Tr.tr("%1 min %2 s").arg(mins).arg(rem) : Tr.tr("%1 min").arg(mins);
            }
            from: 30
            to: 1800
            stepSize: 30
            value: RgbSettings.values.idleTimeout
            onMoved: v => RgbSettings.values.idleTimeout = Math.max(30, Math.round(v / 30) * 30)
        }

        DialogSelectButton {
            visible: RgbSync.allModes.length > 0
            rootParent: root.flickable
            openWidth: Math.min(root.flickable.width * 0.85, Tokens.sizes.nexus.maxDialogWidth + 60)
            icon: "light_mode"
            label: Tr.tr("Lighting mode · %1").arg(RgbSync.defaultModeLabel)
            header: Tr.tr("Lighting mode")
            acceptLabel: Tr.trCtx("Apply to all", "button")
            model: RgbSync.allModes
            onOpenChanged: {
                if (open) {
                    const cur = (RgbSettings.values.defaultMode || "direct").toLowerCase();
                    const match = RgbSync.allModes.find(m => m.id.toLowerCase() === cur);
                    Qt.callLater(() => selectedItem = match ? match.id : null);
                }
            }
            onAccepted: {
                if (!selectedItem)
                    return;
                RgbSync.setGlobalMode(selectedItem, true);
            }
        }

        // Discovered OpenRGB devices
        SectionHeader {
            text: Tr.tr("Devices")
        }

        Repeater {
            model: RgbSync.devices

            ConnectedRect {
                id: devRow

                required property var modelData
                required property int index

                readonly property var dc: RgbSync.deviceConfigFor(modelData.key)
                readonly property string outHex: RgbSync.outputs[modelData.key] ?? ""

                first: index === 0
                Layout.fillWidth: true
                implicitHeight: devLayout.implicitHeight + Tokens.padding.medium * 2

                StateLayer {
                    onClicked: root.openDevice(devRow.modelData.key)
                }

                RowLayout {
                    id: devLayout

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    MaterialIcon {
                        text: RgbSync.deviceIcon(devRow.modelData.type)
                        color: devRow.dc.skip ? Colours.palette.outline : Colours.palette.onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: devRow.modelData.key
                            font: Tokens.font.body.small
                            color: devRow.dc.skip ? Colours.palette.outline : Colours.palette.onSurface
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: Colours.palette.outline
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                            text: {
                                if (devRow.dc.skip)
                                    return Tr.tr("%1 · Excluded").arg(devRow.modelData.type);
                                const mode = RgbSync.activeModes[devRow.modelData.key] || devRow.dc.mode || devRow.modelData.activeMode || RgbSync.defaultModeLabel;
                                const parts = [devRow.modelData.type, Tr.tr("%1 LEDs").arg(devRow.modelData.ledCount), mode];
                                if (devRow.dc.forceMode)
                                    parts.push(Tr.tr("Force mode"));
                                return parts.join(" · ");
                            }
                        }
                    }

                    StyledRect {
                        visible: !devRow.dc.skip && devRow.outHex !== ""
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: Tokens.rounding.full
                        color: devRow.outHex || "transparent"
                        border.width: 1
                        border.color: Colours.palette.outlineVariant
                    }

                    MaterialIcon {
                        text: "chevron_right"
                        color: Colours.palette.onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }

        InfoRow {
            visible: RgbSync.devices.length === 0
            first: true
            icon: "devices_other"
            label: RgbSync.connected ? Tr.tr("No RGB devices found") : Tr.tr("Waiting for OpenRGB")
            subtext: RgbSync.connected ? Tr.tr("If RAM or motherboard LEDs are missing, verify i2c-dev permissions and kernel acpi_enforce_resources=lax") : Tr.tr("Devices will appear here once connected")
            value: ""
        }

        RowButton {
            last: true
            icon: "refresh"
            text: Tr.tr("Rescan devices")
            onClicked: RgbSync.rescan()
        }

        // Global colour pipeline
        SectionHeader {
            text: Tr.tr("Global colour calibration")
        }

        SliderRow {
            first: true
            icon: "brightness_6"
            label: Tr.tr("Brightness")
            valueLabel: `${Math.round(RgbSettings.values.brightness * 100)}%`
            from: 0.05
            to: 2.0
            stepSize: 0.05
            value: RgbSettings.values.brightness
            onMoved: v => RgbSettings.values.brightness = Math.round(v * 100) / 100
        }

        SliderRow {
            icon: "invert_colors"
            label: Tr.tr("Saturation boost")
            valueLabel: `${Math.round(RgbSettings.values.saturation * 100)}%`
            from: 0.5
            to: 2.5
            stepSize: 0.05
            value: RgbSettings.values.saturation
            onMoved: v => RgbSettings.values.saturation = Math.round(v * 100) / 100
        }

        SliderRow {
            icon: "thermostat"
            label: Tr.tr("Colour temperature")
            valueLabel: `${RgbSettings.values.colorTemperature} K`
            from: 1500
            to: 10000
            stepSize: 100
            value: RgbSettings.values.colorTemperature
            onMoved: v => RgbSettings.values.colorTemperature = Math.round(v / 50) * 50
        }

        SliderRow {
            icon: "exposure"
            label: Tr.tr("Gamma")
            valueLabel: RgbSettings.values.gamma.toFixed(2)
            from: 0.2
            to: 3.0
            stepSize: 0.05
            value: RgbSettings.values.gamma
            onMoved: v => RgbSettings.values.gamma = Math.round(v * 100) / 100
        }

        RowButton {
            icon: "tune"
            text: Tr.tr("Live calibration")
            subtext: {
                const n = RgbSync.hueCorrections.length;
                return n > 0 ? Tr.tr("Match LEDs to screen swatches and edit %1 hue corrections").arg(n) : Tr.tr("Match LEDs to screen swatches and add selective hue corrections");
            }
            trailingIcon: "chevron_right"
            disabled: !RgbSync.connected
            onClicked: root.nState.openSubPage(2)
        }

        RowButton {
            last: true
            icon: "restart_alt"
            text: Tr.tr("Reset global calibration")
            subtext: Tr.tr("Restore default brightness, saturation, gamma, temperature and RGB gains")
            onClicked: RgbSync.resetGlobal()
        }

        // OpenRGB server settings
        SectionHeader {
            text: Tr.tr("OpenRGB server")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Automatically start OpenRGB server")
            subtext: Tr.tr("Launch headless openrgb server automatically when localhost is unreachable")
            checked: RgbSettings.values.autoStart
            onToggled: RgbSettings.values.autoStart = checked
        }

        TextFieldRow {
            label: Tr.tr("Host")
            subtext: Tr.tr("SDK server address (usually 127.0.0.1)")
            value: RgbSettings.values.host
            placeholderText: "127.0.0.1"
            onEditingFinished: v => RgbSettings.values.host = v.trim() || "127.0.0.1"
        }

        TextFieldRow {
            label: Tr.tr("Port")
            subtext: Tr.tr("OpenRGB SDK TCP port (default 6742)")
            smallField: true
            value: String(RgbSettings.values.port)
            placeholderText: "6742"
            onEditingFinished: v => {
                const n = parseInt(v, 10);
                if (!isNaN(n) && n >= 1 && n <= 65535)
                    RgbSettings.values.port = n;
            }
        }

        RowButton {
            last: true
            icon: RgbSync.connected ? "sync" : "play_arrow"
            text: RgbSync.connected ? Tr.tr("Reconnect") : (RgbSettings.values.autoStart ? Tr.tr("Start and connect") : Tr.tr("Connect now"))
            subtext: Tr.tr("Reconnect to %1:%2").arg(RgbSettings.values.host).arg(RgbSettings.values.port)
            onClicked: {
                if (!RgbSync.connected && RgbSettings.values.autoStart)
                    RgbSync.startServer();
                RgbSync.reconnect();
            }
        }
    }
}
