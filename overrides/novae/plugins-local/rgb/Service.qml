pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

// Keeps the OpenRGB bridge running for as long as the plugin is installed, and tracks screen idle
// time for optional idle blackout. Stopping shuts down the bridge (and any OpenRGB server it
// started) cleanly before an update or removal.
Scope {
    id: root

    // Debounced timeout value so dragging the idle slider doesn't thrash Wayland idle objects
    property int activeIdleTimeout: Math.max(10, RgbSettings.values.idleTimeout)

    function stop(): void {
        RgbSync.installed = false;
        RgbSync.idle = false;
    }

    Component.onCompleted: RgbSync.installed = true

    Connections {
        function onIdleTimeoutChanged(): void {
            idleSettle.restart();
        }

        target: RgbSettings.values
    }

    Timer {
        id: idleSettle

        interval: 400
        onTriggered: root.activeIdleTimeout = Math.max(10, RgbSettings.values.idleTimeout)
    }

    // Quickshell's IdleMonitor stops firing if `timeout` is mutated after initialization, so
    // recreating it via Variants whenever enabled or timeout changes keeps it reliable.
    Variants {
        model: RgbSettings.values.blackoutOnIdle ? [root.activeIdleTimeout] : []

        IdleMonitor {
            required property int modelData

            enabled: true
            timeout: modelData
            respectInhibitors: true
            onIsIdleChanged: RgbSync.idle = isIdle
            Component.onDestruction: RgbSync.idle = false
        }
    }
}
