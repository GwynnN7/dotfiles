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

// Subpage 1: per-device and per-zone calibration (R/G/B gain, gamma, black point, mode, force_mode,
// skip). Supports a live test-colour bar so all devices can be normalized to match each other
// before global tuning. Leaving the page automatically restores the shell's theme colour.
PageBase {
    id: root

    readonly property string deviceKey: RgbSync.selectedDeviceKey
    readonly property var device: RgbSync.devices.find(d => d.key === root.deviceKey) ?? null
    readonly property var dc: RgbSync.deviceConfigFor(root.deviceKey)
    readonly property string outHex: RgbSync.outputs[root.deviceKey] ?? ""

    // Active per-channel tab: "gain" | "gamma" | "blackPoint"
    property string channelTab: "gain"
    // Which zone is currently expanded for per-zone calibration, or ""
    property string expandedZone: ""

    // Live test-colour preview controls
    property bool testMode: false
    property real testHue: 0.0
    property real testSat: 1.0
    property real testVal: 1.0
    property bool previewWithGlobal: false

    readonly property color testColor: Qt.hsva(root.testHue, root.testSat, root.testVal, 1.0)

    readonly property var presets: [
        {
            label: Tr.tr("Red"),
            h: 0.0,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Green"),
            h: 0.3333,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Blue"),
            h: 0.6667,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Yellow"),
            h: 0.1667,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Cyan"),
            h: 0.5,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Magenta"),
            h: 0.8333,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("White"),
            h: 0.0,
            s: 0.0,
            v: 1.0
        }
    ]

    readonly property var modeModel: {
        const list = [
            {
                id: "__auto__",
                label: Tr.tr("Auto (%1)").arg(RgbSync.defaultModeLabel)
            }
        ];
        for (const m of root.device?.modes ?? [])
            list.push({
                id: m,
                label: m
            });
        return list;
    }

    readonly property string currentModeLabel: root.dc.mode || Tr.tr("Auto (%1)").arg(RgbSync.defaultModeLabel)

    function pushPreview(): void {
        if (root.testMode)
            RgbSync.startPreview(root.testColor, root.previewWithGlobal, "");
        else
            RgbSync.stopPreview();
    }

    function tabRange(tab: string): var {
        if (tab === "gamma")
            return {
                from: 0.2,
                to: 3.0,
                step: 0.02
            };
        if (tab === "blackPoint")
            return {
                from: 0.0,
                to: 0.4,
                step: 0.005
            };
        return {
            from: 0.0,
            to: 2.0,
            step: 0.02
        };
    }

    title: root.deviceKey || Tr.tr("Device calibration")
    isSubPage: true

    onTestModeChanged: root.pushPreview()
    onTestColorChanged: if (root.testMode)
        root.pushPreview()
    onPreviewWithGlobalChanged: if (root.testMode)
        root.pushPreview()
    Component.onDestruction: RgbSync.stopPreview()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Live preview / normalization test colour bar
        SectionHeader {
            first: true
            text: Tr.tr("Live test colour")
        }

        ConnectedRect {
            first: true
            last: !root.testMode
            Layout.fillWidth: true
            implicitHeight: previewHeader.implicitHeight + Tokens.padding.large * 2

            RowLayout {
                id: previewHeader

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.large
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledRect {
                    implicitWidth: 36
                    implicitHeight: 36
                    radius: Tokens.rounding.full
                    color: root.testMode ? root.testColor : (root.outHex || RgbSync.targetColor)
                    border.width: 2
                    border.color: Colours.palette.outlineVariant
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: root.testMode ? Tr.tr("Showing test colour on all devices") : Tr.tr("Showing live shell colour")
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.outHex ? Tr.tr("This device output: %1").arg(root.outHex.toUpperCase()) : Tr.tr("Adjust R/G/B below until all devices match")
                        color: Colours.palette.outline
                        font: Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                }

                TextButton {
                    text: root.testMode ? Tr.tr("Restore theme") : Tr.tr("Test colour")
                    type: root.testMode ? TextButton.Filled : TextButton.Tonal
                    onClicked: root.testMode = !root.testMode
                }
            }
        }

        ConnectedRect {
            visible: root.testMode
            Layout.fillWidth: true
            implicitHeight: presetRow.implicitHeight + Tokens.padding.medium * 2

            Flow {
                id: presetRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.small

                Repeater {
                    model: root.presets

                    StyledRect {
                        id: swatch

                        required property var modelData
                        readonly property color c: Qt.hsva(modelData.h, modelData.s, modelData.v, 1.0)

                        implicitWidth: swatchRow.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: swatchRow.implicitHeight + Tokens.padding.small * 2
                        radius: Tokens.rounding.full
                        color: Colours.tPalette.surfaceContainerHigh

                        StateLayer {
                            onClicked: {
                                root.testHue = swatch.modelData.h;
                                root.testSat = swatch.modelData.s;
                                root.testVal = swatch.modelData.v;
                            }
                        }

                        RowLayout {
                            id: swatchRow

                            anchors.centerIn: parent
                            spacing: Tokens.spacing.extraSmall

                            StyledRect {
                                implicitWidth: 14
                                implicitHeight: 14
                                radius: 7
                                color: swatch.c
                                border.width: 1
                                border.color: Colours.palette.outlineVariant
                            }

                            StyledText {
                                text: swatch.modelData.label
                                font: Tokens.font.label.medium
                            }
                        }
                    }
                }
            }
        }

        SliderRow {
            visible: root.testMode
            icon: "palette"
            label: Tr.tr("Test hue")
            valueLabel: `${Math.round(root.testHue * 360)}°`
            from: 0
            to: 1
            stepSize: 0.01
            value: root.testHue
            onMoved: v => {
                root.testHue = v;
                if (root.testSat < 0.05)
                    root.testSat = 1.0;
            }
        }

        SliderRow {
            visible: root.testMode
            icon: "brightness_6"
            label: Tr.tr("Test brightness")
            valueLabel: `${Math.round(root.testVal * 100)}%`
            from: 0.05
            to: 1.0
            stepSize: 0.05
            value: root.testVal
            onMoved: v => root.testVal = Math.round(v * 100) / 100
        }

        ToggleRow {
            visible: root.testMode
            last: true
            text: Tr.tr("Include global calibration in preview")
            subtext: Tr.tr("Leave off while normalizing devices to each other")
            checked: root.previewWithGlobal
            onToggled: root.previewWithGlobal = checked
        }

        // Device control options
        SectionHeader {
            text: Tr.tr("Device")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Exclude this device")
            subtext: Tr.tr("Leave this controller untouched during RGB updates")
            checked: root.dc.skip
            onToggled: RgbSync.setDeviceField(root.deviceKey, "skip", checked)
        }

        ToggleRow {
            text: Tr.tr("Force mode on every update")
            subtext: Tr.tr("Enable only for controllers that otherwise ignore updates")
            checked: root.dc.forceMode
            onToggled: RgbSync.setDeviceField(root.deviceKey, "forceMode", checked)
        }

        DialogSelectButton {
            rootParent: root.flickable
            openWidth: Math.min(root.flickable.width * 0.85, Tokens.sizes.nexus.maxDialogWidth + 60)
            icon: "light_mode"
            label: Tr.tr("Lighting mode · %1").arg(root.currentModeLabel)
            header: Tr.tr("Lighting mode")
            acceptLabel: Tr.trCtx("Apply", "button")
            model: root.modeModel
            onOpenChanged: {
                if (open)
                    Qt.callLater(() => selectedItem = root.dc.mode || "__auto__");
            }
            onAccepted: {
                if (!selectedItem)
                    return;
                RgbSync.setDeviceField(root.deviceKey, "mode", selectedItem === "__auto__" ? "" : selectedItem);
            }
        }

        // Per-channel calibration
        SectionHeader {
            text: Tr.tr("Per-channel calibration")
        }

        ConnectedRect {
            first: true
            Layout.fillWidth: true
            implicitHeight: tabRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: tabRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.small

                TextButton {
                    text: Tr.tr("Gain")
                    isToggle: true
                    checked: root.channelTab === "gain"
                    type: TextButton.Tonal
                    onClicked: root.channelTab = "gain"
                }

                TextButton {
                    text: Tr.tr("Gamma")
                    isToggle: true
                    checked: root.channelTab === "gamma"
                    type: TextButton.Tonal
                    onClicked: root.channelTab = "gamma"
                }

                TextButton {
                    text: Tr.tr("Black point")
                    isToggle: true
                    checked: root.channelTab === "blackPoint"
                    type: TextButton.Tonal
                    onClicked: root.channelTab = "blackPoint"
                }

                Item {
                    Layout.fillWidth: true
                }

                StyledText {
                    color: Colours.palette.outline
                    font: Tokens.font.label.small
                    text: root.channelTab === "gain" ? Tr.tr("Channel multiplier") : root.channelTab === "gamma" ? Tr.tr("Response curve") : Tr.tr("Minimum PWM floor")
                }
            }
        }

        Repeater {
            model: [
                {
                    ch: 0,
                    label: Tr.tr("Red")
                },
                {
                    ch: 1,
                    label: Tr.tr("Green")
                },
                {
                    ch: 2,
                    label: Tr.tr("Blue")
                }
            ]

            SliderRow {
                required property var modelData
                required property int index
                readonly property var range: root.tabRange(root.channelTab)
                readonly property real currentVal: root.dc[root.channelTab][modelData.ch]

                last: index === 2
                icon: "circle"
                label: modelData.label
                valueLabel: currentVal.toFixed(3)
                from: range.from
                to: range.to
                stepSize: range.step
                value: currentVal
                onMoved: v => RgbSync.setDeviceChannel(root.deviceKey, root.channelTab, modelData.ch, v)
            }
        }

        // Per-zone overrides
        SectionHeader {
            visible: (root.device?.zones?.length ?? 0) > 0
            text: Tr.tr("Zones")
        }

        Repeater {
            model: root.device?.zones ?? []

            ColumnLayout {
                id: zoneGroup

                required property var modelData
                required property int index
                readonly property var zc: RgbSync.zoneConfigFor(root.deviceKey, modelData.name)
                readonly property bool expanded: root.expandedZone === modelData.name
                readonly property bool isFirst: index === 0
                readonly property bool isLast: index === ((root.device?.zones?.length ?? 1) - 1)

                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall / 2

                ToggleRow {
                    first: zoneGroup.isFirst
                    last: zoneGroup.isLast && !zoneGroup.expanded
                    text: zoneGroup.modelData.name
                    subtext: zoneGroup.zc.skip ? Tr.tr("%1 LEDs · Blacked out").arg(zoneGroup.modelData.ledsCount) : Tr.tr("%1 LEDs · Tap tune icon for per-zone gain/gamma").arg(zoneGroup.modelData.ledsCount)
                    actionIcon: zoneGroup.expanded ? "expand_less" : "tune"
                    checked: !zoneGroup.zc.skip
                    onToggled: RgbSync.setZoneField(root.deviceKey, zoneGroup.modelData.name, "skip", !checked)
                    onActionClicked: root.expandedZone = zoneGroup.expanded ? "" : zoneGroup.modelData.name
                }

                SliderRow {
                    visible: zoneGroup.expanded && !zoneGroup.zc.skip
                    icon: "circle"
                    label: Tr.tr("%1 · Red gain").arg(zoneGroup.modelData.name)
                    valueLabel: zoneGroup.zc.gain[0].toFixed(2)
                    from: 0
                    to: 2
                    stepSize: 0.02
                    value: zoneGroup.zc.gain[0]
                    onMoved: v => RgbSync.setZoneChannel(root.deviceKey, zoneGroup.modelData.name, "gain", 0, v)
                }

                SliderRow {
                    visible: zoneGroup.expanded && !zoneGroup.zc.skip
                    icon: "circle"
                    label: Tr.tr("%1 · Green gain").arg(zoneGroup.modelData.name)
                    valueLabel: zoneGroup.zc.gain[1].toFixed(2)
                    from: 0
                    to: 2
                    stepSize: 0.02
                    value: zoneGroup.zc.gain[1]
                    onMoved: v => RgbSync.setZoneChannel(root.deviceKey, zoneGroup.modelData.name, "gain", 1, v)
                }

                SliderRow {
                    visible: zoneGroup.expanded && !zoneGroup.zc.skip
                    icon: "circle"
                    label: Tr.tr("%1 · Blue gain").arg(zoneGroup.modelData.name)
                    valueLabel: zoneGroup.zc.gain[2].toFixed(2)
                    from: 0
                    to: 2
                    stepSize: 0.02
                    value: zoneGroup.zc.gain[2]
                    onMoved: v => RgbSync.setZoneChannel(root.deviceKey, zoneGroup.modelData.name, "gain", 2, v)
                }

                RowButton {
                    visible: zoneGroup.expanded
                    last: zoneGroup.isLast
                    icon: "restart_alt"
                    text: Tr.tr("Reset zone %1").arg(zoneGroup.modelData.name)
                    onClicked: RgbSync.resetZone(root.deviceKey, zoneGroup.modelData.name)
                }
            }
        }

        // Reset device
        SectionHeader {
            text: Tr.tr("Reset")
        }

        RowButton {
            first: true
            last: true
            icon: "restart_alt"
            text: Tr.tr("Reset this device's calibration")
            subtext: Tr.tr("Clear gain, gamma, black point, mode and zone overrides for %1").arg(root.deviceKey)
            onClicked: RgbSync.resetDevice(root.deviceKey)
        }
    }
}
