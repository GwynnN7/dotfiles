import QtQuick

// Keeps the IPC bridge to caelestia-connectd active for as long as the plugin is installed
QtObject {
    function stop(): void {
        Connect.installed = false;
    }

    Component.onCompleted: Connect.installed = true
    Component.onDestruction: Connect.installed = false
}
