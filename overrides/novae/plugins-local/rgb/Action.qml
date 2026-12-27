import QtQuick
import Caelestia.I18n

// Quick toggle for synced RGB lighting in the launcher, desktop right-click menu and utilities panel
QtObject {
    readonly property string name: Tr.tr("RGB lighting")
    readonly property string icon: "lightbulb"
    readonly property string description: Tr.tr("Toggle synced OpenRGB hardware lighting on or off")
    readonly property string command: "rgb"
    readonly property bool active: RgbSync.lightsOn

    function run(screen: string): void {
        RgbSync.toggleBlackout();
    }
}
