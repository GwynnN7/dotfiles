pragma Singleton

import Quickshell.Io
import qs.components.plugins

// Saved in ~/.config/caelestia/plugins/connect.json
PluginSettings {
    property alias values: values

    plugin: "connect"

    JsonAdapter {
        id: values

        property bool autoStartDaemon: true
        property bool showWhenEmpty: false
        property string appCommand: ""
    }
}
