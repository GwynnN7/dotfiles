pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls

// Hover popout for the taskbar icon: paired devices with quick actions, incoming pairing requests,
// active transfers, nearby unpaired devices, and a button to launch the standalone app.
ColumnLayout {
    id: root

    implicitWidth: 320
    spacing: Tokens.spacing.small

    RowLayout {
        Layout.topMargin: Tokens.padding.extraSmall
        Layout.rightMargin: Tokens.padding.extraSmall
        Layout.fillWidth: true

        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("Caelestia Connect")
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        IconButton {
            visible: Connect.running
            type: IconButton.Text
            icon: "refresh"
            onClicked: Connect.refresh()
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: !Connect.running
        spacing: Tokens.spacing.small

        StyledText {
            Layout.fillWidth: true
            text: Connect.appChecked && !Connect.appInstalled && !ConnectSettings.values.appCommand.trim() ? Tr.tr("caelestia-connect is not installed") : Tr.tr("Service not running")
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        IconTextButton {
            Layout.fillWidth: true
            visible: Connect.appInstalled || ConnectSettings.values.appCommand.trim() !== ""
            inactiveColour: Colours.palette.primaryContainer
            inactiveOnColour: Colours.palette.onPrimaryContainer
            verticalPadding: Tokens.padding.extraSmall
            icon: "play_arrow"
            text: Tr.tr("Start service")
            onClicked: Connect.startService()
        }
    }

    Repeater {
        model: ScriptModel {
            values: Connect.pairRequests
        }

        PairRequestCard {}
    }

    StyledText {
        Layout.rightMargin: Tokens.padding.extraSmall
        Layout.fillWidth: true
        visible: Connect.running && Connect.paired.length === 0 && Connect.pairRequests.length === 0
        text: `${Tr.tr("No paired devices")} · ${Tr.tr("Open KDE Connect on your phone")}`
        color: Colours.palette.onSurfaceVariant
        font: Tokens.font.body.small
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: ScriptModel {
            values: [...Connect.paired].sort((a, b) => Number(b.reachable) - Number(a.reachable))
        }

        DeviceCard {}
    }

    Repeater {
        model: ScriptModel {
            values: Connect.transfers
        }

        TransferRow {}
    }

    StyledText {
        Layout.topMargin: Tokens.spacing.small
        visible: Connect.available.filter(d => d.pairState !== "requestedByPeer").length > 0
        text: Tr.tr("Available devices")
        color: Colours.palette.onSurfaceVariant
        font: Tokens.font.body.small
    }

    Repeater {
        model: ScriptModel {
            values: Connect.available.filter(d => d.pairState !== "requestedByPeer")
        }

        AvailableDeviceRow {}
    }

    IconTextButton {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        visible: Connect.appInstalled || ConnectSettings.values.appCommand.trim() !== ""
        inactiveColour: Colours.palette.primaryContainer
        inactiveOnColour: Colours.palette.onPrimaryContainer
        verticalPadding: Tokens.padding.extraSmall
        text: Tr.tr("Open app")
        icon: "phonelink_setup"
        onClicked: Connect.openApp([])
    }
}
