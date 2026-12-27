pragma Singleton

import Quickshell.Io
import qs.components.plugins

PluginSettings {
    property alias values: values

    plugin: "rgb"

    JsonAdapter {
        id: values

        property bool enabled: true
        property bool blackout: false

        // OpenRGB SDK server connection
        property bool autoStart: true
        property string host: "127.0.0.1"
        property int port: 6742

        // Colour source and session behaviour
        property string colorSource: "primaryPaletteKeyColour"
        property string customColor: "#ce93d8"
        property bool followAlbum: true
        property bool followPreview: false
        property bool blackoutOnLock: false
        property bool blackoutOnIdle: false
        property int idleTimeout: 300

        // Global colour pipeline
        property real brightness: 1.0
        property real saturation: 1.5
        property real gamma: 1.0
        property int colorTemperature: 6500
        property real gainR: 1.0
        property real gainG: 1.0
        property real gainB: 1.0
        property string defaultMode: "direct"
    }
}
