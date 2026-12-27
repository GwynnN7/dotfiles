import QtQuick
import Caelestia.I18n

// Settings → Devices → RGB lighting, plus subpages for per-device calibration and live studio
QtObject {
    readonly property string name: Tr.tr("RGB lighting")
    readonly property string icon: "lightbulb"
    readonly property string description: Tr.tr("Sync and Calibrate OpenRGB hardware lighting")
    readonly property string category: "devices"
    readonly property string keywords: "rgb openrgb led lights lighting keyboard ram gpu fan calibration kelvin colour color"
    readonly property list<url> pages: [Qt.resolvedUrl("RgbPage.qml"), Qt.resolvedUrl("DeviceCalibrationPage.qml"), Qt.resolvedUrl("CalibrationPage.qml")]
}
