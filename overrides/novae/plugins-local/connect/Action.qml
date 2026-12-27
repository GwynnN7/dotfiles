import QtQuick
import Caelestia.I18n

// Opens the standalone Caelestia Connect app from the launcher, desktop menu and utilities panel
QtObject {
    readonly property string name: Tr.tr("Caelestia Connect")
    readonly property string icon: "phonelink"
    readonly property string description: Tr.tr("Open the Caelestia Connect app")
    readonly property string command: "connect"
    readonly property bool active: Connect.connected.length > 0

    function run(screen: string): void {
        Connect.openApp([]);
    }
}
