import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property SheetHost host
    required property string layerName
    property int preferredWidth: 464
    property int preferredHeight: 0 // zero fills the available height
    property color outline: palette.border
    property Item initialFocus: card
    readonly property var palette: host.palette
    readonly property bool opened: host.surfaceReady
    default property alias body: card.data

    screen: host.targetScreen
    visible: opened
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#33000000"
    WlrLayershell.namespace: layerName
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: if (visible && initialFocus) initialFocus.forceActiveFocus()

    MouseArea { anchors.fill: parent; onClicked: root.host.close() }
    Rectangle {
        id: card
        anchors { top: parent.top; right: parent.right; topMargin: root.host.barHeight + 8; rightMargin: 8 }
        width: Math.min(root.preferredWidth, parent.width - 16)
        readonly property int availableHeight: parent.height - root.host.barHeight - 16
        height: root.preferredHeight ? Math.min(root.preferredHeight, availableHeight) : availableHeight
        color: root.palette.background
        border.color: root.outline
        focus: true
        Keys.onEscapePressed: root.host.close()
        MouseArea { anchors.fill: parent }
    }
}
