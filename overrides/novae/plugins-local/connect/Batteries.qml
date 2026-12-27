import QtQuick
import Caelestia.I18n

// Connected devices' battery levels for the desktop batteries widget
QtObject {
    readonly property var devices: Connect.connected.filter(d => Connect.battery(d) >= 0).map(dev => ({
                name: dev.name,
                detail: Connect.charging(dev) ? Tr.tr("Charging") : Tr.tr("Phone"),
                icon: Connect.deviceIcon(dev),
                value: Connect.battery(dev) / 100,
                charging: Connect.charging(dev)
            }))
}
