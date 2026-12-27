pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

// Taskbar mark for Caelestia Connect. Clicking opens the companion app; hovering opens Popout.qml.
StyledRect {
    id: root

    readonly property var device: Connect.primary
    readonly property bool transferring: Connect.transfers.length > 0
    readonly property bool knownProgress: Connect.transferProgress >= 0
    readonly property bool pairPending: Connect.pairRequests.length > 0
    readonly property color accent: {
        if (Connect.hasLowBattery)
            return Colours.palette.error;
        if (pairPending || transferring || device?.reachable)
            return Colours.palette.primary;
        return Colours.palette.onSurfaceVariant;
    }
    readonly property int size: Tokens.sizes.bar.innerWidth

    implicitWidth: root.size
    implicitHeight: root.size

    color: Colours.tPalette.surfaceContainer
    radius: Tokens.rounding.full

    CircularProgress {
        id: ring

        anchors.fill: parent
        anchors.margins: Tokens.padding.extraSmall / 2

        visible: root.transferring
        strokeWidth: 3
        value: root.knownProgress ? Connect.transferProgress : 0.25
        fgColour: Colours.palette.primary
        bgColour: Qt.alpha(Colours.palette.outlineVariant, 0.6)

        RotationAnimator on rotation {
            running: root.transferring && root.visible && !root.knownProgress && PowerSaving.animations
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 1400
        }

        Binding {
            target: ring
            property: "rotation"
            value: 0
            when: root.knownProgress || !PowerSaving.animations
        }
    }

    MaterialIcon {
        id: icon

        anchors.centerIn: parent

        animate: true
        text: {
            if (root.pairPending)
                return "phonelink_ring";
            if (!root.device)
                return "phonelink";
            return root.device.reachable ? Connect.deviceIcon(root.device) : "phonelink_off";
        }
        color: root.accent
        fill: (root.pairPending || root.device?.reachable) ? 1 : 0
        fontStyle: Tokens.font.icon.small

        SequentialAnimation on opacity {
            running: root.pairPending && root.visible && PowerSaving.animations
            alwaysRunToEnd: true
            loops: Animation.Infinite

            Anim {
                from: 1
                to: 0.25
                duration: Tokens.anim.durations.large
                easing: Tokens.anim.standardAccel
            }
            Anim {
                from: 0.25
                to: 1
                duration: Tokens.anim.durations.large
                easing: Tokens.anim.standardDecel
            }
        }
    }

    StateLayer {
        radius: Tokens.rounding.full
        color: root.accent

        onClicked: Connect.openApp([])
    }
}
