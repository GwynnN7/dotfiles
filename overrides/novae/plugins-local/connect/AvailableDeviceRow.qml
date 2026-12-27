pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls

RowLayout {
    id: avail

    required property var modelData

    Layout.fillWidth: true
    Layout.rightMargin: Tokens.padding.extraSmall
    spacing: Tokens.spacing.small

    MaterialIcon {
        text: Connect.deviceIcon(avail.modelData)
    }

    StyledText {
        Layout.fillWidth: true
        text: avail.modelData.name
        elide: Text.ElideRight
    }

    IconTextButton {
        type: IconTextButton.Tonal
        verticalPadding: Tokens.padding.extraSmall
        icon: avail.modelData.pairState === "requested" ? "hourglass_top" : "link"
        text: avail.modelData.pairState === "requested" ? avail.modelData.verificationKey : Tr.tr("Pair")
        onClicked: avail.modelData.pairState === "requested" ? Connect.reject(avail.modelData.id) : Connect.pair(avail.modelData.id)
    }
}
