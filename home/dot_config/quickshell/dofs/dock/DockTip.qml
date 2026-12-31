import QtQuick
import Quickshell

PopupWindow {
    id: root
    required property var palette
    property Item tile: null
    function begin(item) {
        delay.restart();
        tile = item;
    }
    function end(item) {
        if (tile !== item) return;
        tile = null;
        delay.stop();
    }
    anchor.item: tile
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: Edges.Top | Edges.Right
    anchor.margins.top: 8
    visible: !!tile && tile.visible && !delay.running
    Timer { id: delay; interval: 450 }
    implicitWidth: Math.min(520, tip.implicitWidth + 20)
    implicitHeight: tip.implicitHeight + 14
    color: palette.background
    Rectangle { anchors.fill: parent; color: "transparent"; border.color: root.palette.border }
    Text {
        id: tip
        anchors.fill: parent
        anchors.margins: 7
        text: root.visible ? root.tile.tipText() : ""
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: root.palette.text
        font.family: "Inter"
        font.pixelSize: 12
    }
}
