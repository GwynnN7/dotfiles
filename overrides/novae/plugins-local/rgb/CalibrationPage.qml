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

// Subpage 2: live visual calibration studio. Displays a large true-colour reference block on screen
// with quick reference colour swatches while tuning global parameters and selective hue corrections
// in real time. Restores the shell's theme colour automatically on exit.
PageBase {
    id: root

    property real refHue: 0.0
    property real refSat: 1.0
    property real refVal: 1.0

    readonly property color refColor: Qt.hsva(root.refHue, root.refSat, root.refVal, 1.0)
    readonly property color refTextColor: Colours.on(root.refColor)

    readonly property var stepSwatches: [
        {
            label: Tr.tr("Red"),
            h: 0.0,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Orange"),
            h: 0.0833,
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
            label: Tr.tr("Green"),
            h: 0.3333,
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
            label: Tr.tr("Blue"),
            h: 0.6667,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Purple"),
            h: 0.7778,
            s: 1.0,
            v: 1.0
        },
        {
            label: Tr.tr("Magenta"),
            h: 0.8889,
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

    function pushPreview(): void {
        RgbSync.startPreview(root.refColor, true, "");
    }

    title: Tr.tr("Calibration studio")
    isSubPage: true

    onRefColorChanged: root.pushPreview()
    Component.onCompleted: root.pushPreview()
    Component.onDestruction: RgbSync.stopPreview()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Reference colour card
        StyledRect {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spacing.small
            implicitHeight: 132
            radius: Tokens.rounding.extraLarge
            color: root.refColor
            border.width: 1
            border.color: Colours.palette.outlineVariant

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        text: Tr.tr("REFERENCE COLOUR")
                        color: root.refTextColor
                        opacity: 0.78
                        font: Tokens.font.label.medium
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        text: root.refSat > 0.01 ? Tr.tr("Hue %1° · Sat %2% · Val %3%").arg(Math.round(root.refHue * 360)).arg(Math.round(root.refSat * 100)).arg(Math.round(root.refVal * 100)) : Tr.tr("White · Val %1%").arg(Math.round(root.refVal * 100))
                        color: root.refTextColor
                        opacity: 0.85
                        font: Tokens.font.label.medium
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        text: RgbSync.hexOf(root.refColor).toUpperCase()
                        color: root.refTextColor
                        font: Tokens.font.mono.large
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        text: Tr.tr("Tune below until LEDs match this swatch")
                        color: root.refTextColor
                        opacity: 0.8
                        font: Tokens.font.label.small
                    }
                }
            }
        }

        // Reference colour swatches
        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: stepFlow.implicitHeight + Tokens.padding.large * 2

            Flow {
                id: stepFlow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.small

                Repeater {
                    model: root.stepSwatches

                    StyledRect {
                        id: stepChip

                        required property var modelData
                        readonly property color c: Qt.hsva(modelData.h, modelData.s, modelData.v, 1.0)
                        readonly property bool selected: Math.abs(root.refHue - modelData.h) < 0.01 && Math.abs(root.refSat - modelData.s) < 0.01

                        implicitWidth: chipRow.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: chipRow.implicitHeight + Tokens.padding.small * 2
                        radius: Tokens.rounding.full
                        color: selected ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainerHigh

                        StateLayer {
                            onClicked: {
                                root.refHue = stepChip.modelData.h;
                                root.refSat = stepChip.modelData.s;
                                root.refVal = stepChip.modelData.v;
                            }
                        }

                        RowLayout {
                            id: chipRow

                            anchors.centerIn: parent
                            spacing: Tokens.spacing.extraSmall

                            StyledRect {
                                implicitWidth: 14
                                implicitHeight: 14
                                radius: 7
                                color: stepChip.c
                                border.width: 1
                                border.color: Colours.palette.outlineVariant
                            }

                            StyledText {
                                text: stepChip.modelData.label
                                color: stepChip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                                font: Tokens.font.label.medium
                            }
                        }
                    }
                }
            }
        }

        // Global tuning sliders
        SectionHeader {
            text: Tr.tr("Global tuning")
        }

        SliderRow {
            first: true
            icon: "brightness_6"
            label: Tr.tr("Brightness")
            valueLabel: `${Math.round(RgbSettings.values.brightness * 100)}%`
            from: 0.05
            to: 2.0
            stepSize: 0.02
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
            stepSize: 50
            value: RgbSettings.values.colorTemperature
            onMoved: v => RgbSettings.values.colorTemperature = Math.round(v / 50) * 50
        }

        SliderRow {
            icon: "exposure"
            label: Tr.tr("Gamma")
            valueLabel: RgbSettings.values.gamma.toFixed(2)
            from: 0.2
            to: 3.0
            stepSize: 0.02
            value: RgbSettings.values.gamma
            onMoved: v => RgbSettings.values.gamma = Math.round(v * 100) / 100
        }

        SliderRow {
            icon: "circle"
            label: Tr.tr("Global Red gain")
            valueLabel: RgbSettings.values.gainR.toFixed(2)
            from: 0.0
            to: 2.0
            stepSize: 0.02
            value: RgbSettings.values.gainR
            onMoved: v => RgbSettings.values.gainR = Math.round(v * 100) / 100
        }

        SliderRow {
            icon: "circle"
            label: Tr.tr("Global Green gain")
            valueLabel: RgbSettings.values.gainG.toFixed(2)
            from: 0.0
            to: 2.0
            stepSize: 0.02
            value: RgbSettings.values.gainG
            onMoved: v => RgbSettings.values.gainG = Math.round(v * 100) / 100
        }

        SliderRow {
            last: true
            icon: "circle"
            label: Tr.tr("Global Blue gain")
            valueLabel: RgbSettings.values.gainB.toFixed(2)
            from: 0.0
            to: 2.0
            stepSize: 0.02
            value: RgbSettings.values.gainB
            onMoved: v => RgbSettings.values.gainB = Math.round(v * 100) / 100
        }

        // Selective hue corrections
        SectionHeader {
            text: Tr.tr("Hue corrections")
        }

        Repeater {
            model: RgbSync.hueCorrections

            ConnectedRect {
                id: corrCard

                required property var modelData
                required property int index

                readonly property real center: Number(modelData.hueCenter) || 0
                readonly property real bandWidth: Number(modelData.hueWidth) || 0.1
                readonly property var gain: Array.isArray(modelData.gain) && modelData.gain.length === 3 ? modelData.gain : [1.0, 1.0, 1.0]

                function setGain(ch: int, val: real): void {
                    const g = corrCard.gain.slice();
                    g[ch] = Math.round(val * 100) / 100;
                    RgbSync.updateHueCorrection(corrCard.index, {
                        gain: g
                    });
                }

                first: index === 0
                Layout.fillWidth: true
                implicitHeight: corrCol.implicitHeight + Tokens.padding.large * 2

                ColumnLayout {
                    id: corrCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Tokens.padding.large
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.small

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        StyledRect {
                            implicitWidth: 16
                            implicitHeight: 16
                            radius: 8
                            color: Qt.hsva(corrCard.center, 1.0, 1.0, 1.0)
                            border.width: 1
                            border.color: Colours.palette.outlineVariant
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: Tr.tr("Hue %1° · width %2°").arg(Math.round(corrCard.center * 360)).arg(Math.round(corrCard.bandWidth * 360))
                            font: Tokens.font.body.small
                            elide: Text.ElideRight
                        }

                        IconButton {
                            icon: "delete"
                            type: IconButton.Text
                            isRound: true
                            onClicked: RgbSync.removeHueCorrection(corrCard.index)
                        }
                    }

                    MiniSlider {
                        label: Tr.tr("Centre")
                        valueLabel: `${Math.round(corrCard.center * 360)}°`
                        from: 0
                        to: 1
                        value: corrCard.center
                        onMoved: v => RgbSync.updateHueCorrection(corrCard.index, {
                                hueCenter: Math.round(v * 1000) / 1000
                            })
                    }

                    MiniSlider {
                        label: Tr.tr("Width")
                        valueLabel: `${Math.round(corrCard.bandWidth * 360)}°`
                        from: 0.02
                        to: 0.5
                        value: corrCard.bandWidth
                        onMoved: v => RgbSync.updateHueCorrection(corrCard.index, {
                                hueWidth: Math.round(v * 1000) / 1000
                            })
                    }

                    MiniSlider {
                        label: Tr.tr("Red")
                        valueLabel: corrCard.gain[0].toFixed(2)
                        from: 0
                        to: 2
                        value: corrCard.gain[0]
                        onMoved: v => corrCard.setGain(0, v)
                    }

                    MiniSlider {
                        label: Tr.tr("Green")
                        valueLabel: corrCard.gain[1].toFixed(2)
                        from: 0
                        to: 2
                        value: corrCard.gain[1]
                        onMoved: v => corrCard.setGain(1, v)
                    }

                    MiniSlider {
                        label: Tr.tr("Blue")
                        valueLabel: corrCard.gain[2].toFixed(2)
                        from: 0
                        to: 2
                        value: corrCard.gain[2]
                        onMoved: v => corrCard.setGain(2, v)
                    }
                }
            }
        }

        RowButton {
            first: RgbSync.hueCorrections.length === 0
            last: true
            icon: "add"
            text: Tr.tr("Add correction at current hue")
            subtext: Tr.tr("Fix a specific problem colour")
            onClicked: RgbSync.addHueCorrection(root.refHue)
        }
    }

    component MiniSlider: RowLayout {
        id: ms

        property string label
        property string valueLabel
        property real from: 0
        property real to: 1
        property real value

        signal moved(v: real)

        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        StyledText {
            Layout.preferredWidth: 56
            text: ms.label
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.label.medium
        }

        StyledSlider {
            Layout.fillWidth: true
            implicitHeight: Tokens.padding.medium * 2
            radius: Tokens.rounding.small
            value: ms.to === ms.from ? 0 : Math.max(0, Math.min(1, (ms.value - ms.from) / (ms.to - ms.from)))
            onInteraction: p => ms.moved(ms.from + Math.max(0, Math.min(1, p)) * (ms.to - ms.from))
        }

        StyledText {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            text: ms.valueLabel
            color: Colours.palette.outline
            font: Tokens.font.label.small
        }
    }
}
