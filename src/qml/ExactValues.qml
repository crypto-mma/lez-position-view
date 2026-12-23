import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// The module's own integers and addresses, folded away until asked for.
ColumnLayout {
    id: root

    property var rows: []
    property string note: ""
    property bool open: false

    spacing: Theme.spacing.small

    LogosButton {
        objectName: root.objectName + "Toggle"
        text: root.open ? qsTr("Hide exact values") : qsTr("Show exact values")
        onClicked: root.open = !root.open
    }

    ColumnLayout {
        visible: root.open
        Layout.fillWidth: true
        spacing: Theme.spacing.small

        Repeater {
            model: root.rows

            ColumnLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                spacing: Theme.spacing.tiny

                LogosText {
                    text: row.modelData.label
                    font.pixelSize: Theme.typography.secondaryText
                    color: Theme.palette.textSecondary
                }
                LogosCopyableText {
                    Layout.fillWidth: true
                    text: row.modelData.value ?? ""
                }
            }
        }
        LogosText {
            Layout.fillWidth: true
            text: root.note
            font.pixelSize: Theme.typography.secondaryText
            color: Theme.palette.textSecondary
            wrapMode: Text.Wrap
        }
    }
}
