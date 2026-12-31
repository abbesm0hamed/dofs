import QtQuick

// A separate hit target keeps all three app mouse buttons unchanged.
Item {
    id: root
    required property var palette
    required property bool checked
    required property DockTip tip
    function tipText() { return checked ? "Hide dock background" : "Show dock background"; }
    signal toggled()
    implicitWidth: 22
    Accessible.role: Accessible.CheckBox
    Accessible.name: "Dock background"
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.onPressAction: toggled()

    Rectangle {
        anchors.centerIn: parent
        width: 10
        height: 20
        radius: 5
        color: Qt.alpha(root.palette.background, mouse.containsMouse ? 1 : 0.76)
        border.color: Qt.alpha(root.palette.text, mouse.containsMouse ? 0.72 : 0.28)
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.checked ? 2 : 12
            Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            width: 6
            height: 6
            radius: 3
            color: root.checked || mouse.containsMouse ? root.palette.accent : root.palette.muted
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.tip.begin(root)
        onExited: root.tip.end(root)
        onClicked: {
            root.tip.end(root);
            root.toggled();
        }
    }
}
