import QtQuick
import QtQuick.Controls

Button {
    id: control
    required property var colors
    property bool primary: false
    property bool danger: false
    property bool quiet: false
    implicitHeight: 34
    horizontalPadding: 13
    opacity: enabled ? 1 : 0.45
    contentItem: Text {
        text: control.text
        textFormat: Text.PlainText
        font.family: "Inter"
        font.pixelSize: 13
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        color: control.primary ? control.colors.background : control.danger ? control.colors.red : control.colors.text
    }
    background: Rectangle {
        color: control.primary ? control.colors.accent : control.hovered ? control.colors.surface
            : control.quiet ? "transparent" : Qt.alpha(control.colors.surface, 0.62)
        opacity: control.down ? 0.7 : 1
        border.width: control.visualFocus ? 2 : 0
        border.color: control.colors.text
    }
}
