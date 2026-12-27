import QtQuick
import Caelestia.I18n

// Shows paired/connected phone status in the taskbar. Hovering the taskbar icon opens the quick-action popout.
QtObject {
    readonly property string name: Tr.tr("Caelestia Connect")
    readonly property bool shown: Connect.shown
    readonly property bool urgent: Connect.urgent
    readonly property url bubble: Qt.resolvedUrl("Bubble.qml")
    readonly property url bar: Qt.resolvedUrl("BarIcon.qml")
    readonly property url details: Qt.resolvedUrl("Popout.qml")
}
