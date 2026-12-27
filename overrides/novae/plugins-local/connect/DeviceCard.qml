pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls

ColumnLayout {
    id: dev

    required property var modelData
    readonly property var st: modelData.state ?? {}
    readonly property int charge: Connect.battery(modelData)
    readonly property var player: {
        const m = st.mprisremote;
        if (!m || !m.players?.length)
            return null;
        return m.players.find(p => p.name === m.current) ?? m.players[0];
    }

    Layout.fillWidth: true
    Layout.rightMargin: Tokens.padding.extraSmall
    spacing: Tokens.spacing.small
    opacity: modelData.reachable ? 1 : 0.6

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        StyledRect {
            implicitWidth: implicitHeight
            implicitHeight: devIcon.implicitHeight + Tokens.padding.small * 2
            radius: Tokens.rounding.full
            color: dev.modelData.reachable ? Colours.palette.primaryContainer : Colours.palette.surfaceContainerHighest

            MaterialIcon {
                id: devIcon

                anchors.centerIn: parent
                text: Connect.deviceIcon(dev.modelData)
                color: dev.modelData.reachable ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
                fill: 1
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: dev.modelData.name
                elide: Text.ElideRight
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: Colours.palette.onSurfaceVariant
                font: Tokens.font.body.small
                text: {
                    if (!dev.modelData.reachable)
                        return Tr.tr("Disconnected");
                    const parts = [Tr.tr("Connected")];
                    const unread = dev.st.sms?.unread ?? 0;
                    if (unread > 0)
                        parts.push(Tr.tr("%1 unread").arg(unread));
                    return parts.join(" · ");
                }
            }
        }

        MaterialIcon {
            visible: dev.modelData.reachable && Connect.signal(dev.modelData) >= 0
            text: Connect.signalIcon(Connect.signal(dev.modelData))
            color: Colours.palette.onSurfaceVariant
        }

        MaterialIcon {
            visible: dev.modelData.reachable && dev.charge >= 0
            text: Connect.batteryIcon(dev.charge, Connect.charging(dev.modelData))
            color: dev.charge <= 15 && !Connect.charging(dev.modelData) ? Colours.palette.error : Colours.palette.onSurfaceVariant
            fill: 1
        }

        StyledText {
            visible: dev.modelData.reachable && dev.charge >= 0
            text: `${dev.charge}%`
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.body.small
        }
    }

    // Quick actions
    RowLayout {
        Layout.fillWidth: true
        visible: dev.modelData.reachable
        spacing: Tokens.spacing.small

        QuickAction {
            icon: "notifications_active"
            available: Connect.loaded(dev.modelData, "ping")
            onTriggered: {
                Connect.ping(dev.modelData.id);
                Toaster.toast(Tr.tr("Ping sent"), dev.modelData.name, "notifications_active", Toast.Info);
            }
        }
        QuickAction {
            icon: "ring_volume"
            available: Connect.loaded(dev.modelData, "findmyphone")
            onTriggered: {
                Connect.ring(dev.modelData.id);
                Toaster.toast(Tr.tr("Ringing %1").arg(dev.modelData.name), "", "ring_volume", Toast.Info);
            }
        }
        QuickAction {
            icon: "upload_file"
            available: Connect.loaded(dev.modelData, "share")
            onTriggered: Connect.sendFiles(dev.modelData.id)
        }
        QuickAction {
            icon: "content_paste_go"
            available: Connect.loaded(dev.modelData, "clipboard")
            onTriggered: {
                Connect.sendClipboard(dev.modelData.id);
                Toaster.toast(Tr.tr("Clipboard sent"), dev.modelData.name, "content_paste_go", Toast.Info);
            }
        }
        QuickAction {
            icon: "folder_open"
            available: Connect.loaded(dev.modelData, "sftp")
            onTriggered: Connect.browse(dev.modelData.id)
        }
        QuickAction {
            icon: "sms"
            available: Connect.loaded(dev.modelData, "sms")
            onTriggered: Connect.openApp(["--device", dev.modelData.id, "--page", "messages"])
        }
    }

    // Media playing on the device
    StyledRect {
        Layout.fillWidth: true
        visible: dev.modelData.reachable && dev.player !== null
        implicitHeight: mediaRow.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainerHigh

        RowLayout {
            id: mediaRow

            anchors.fill: parent
            anchors.margins: Tokens.padding.small
            spacing: Tokens.spacing.small

            ClipRect {
                implicitWidth: 36
                implicitHeight: 36
                radius: Tokens.rounding.small
                color: Colours.palette.surfaceContainerHighest

                Image {
                    anchors.fill: parent
                    visible: (dev.player?.art ?? "") !== ""
                    source: dev.player?.art ? `file://${dev.player.art}` : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 72
                    sourceSize.height: 72
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !(dev.player?.art)
                    text: "music_note"
                    color: Colours.palette.onSurfaceVariant
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: dev.player?.title || dev.player?.name || ""
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: dev.player?.artist || dev.player?.name || ""
                    elide: Text.ElideRight
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.body.small
                }
            }

            IconButton {
                type: IconButton.Text
                icon: "skip_previous"
                onClicked: Connect.media(dev.modelData.id, "Previous")
            }
            IconButton {
                type: IconButton.Text
                icon: dev.player?.playing ? "pause" : "play_arrow"
                onClicked: Connect.media(dev.modelData.id, "PlayPause")
            }
            IconButton {
                type: IconButton.Text
                icon: "skip_next"
                onClicked: Connect.media(dev.modelData.id, "Next")
            }
        }
    }

    StyledText {
        readonly property int count: dev.st.notifications?.items?.length ?? 0

        visible: dev.modelData.reachable && count > 0
        text: count === 1 ? Tr.tr("1 notification") : Tr.tr("%1 notifications").arg(count)
        color: Colours.palette.onSurfaceVariant
        font: Tokens.font.body.small
    }

    component QuickAction: IconButton {
        property bool available: true
        signal triggered

        visible: available
        type: IconButton.Tonal
        onClicked: triggered()
    }
}
