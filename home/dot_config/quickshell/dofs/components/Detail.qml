import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var colors
    required property string title
    property string subtitle: ""
    property bool connected: false
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    spacing: 4
    Text {
        Layout.fillWidth: true
        text: root.title
        textFormat: Text.PlainText
        font.family: "Inter"
        font.pixelSize: 14
        font.weight: Font.Medium
        color: root.colors.text
        elide: Text.ElideRight
    }
    Text {
        Layout.fillWidth: true
        visible: !!text
        text: root.subtitle
        textFormat: Text.PlainText
        font.family: "Inter"
        font.pixelSize: 12
        color: root.connected ? root.colors.green : root.colors.muted
        wrapMode: Text.Wrap
    }
}
