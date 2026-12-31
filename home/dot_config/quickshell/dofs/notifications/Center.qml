import "../components"

SheetWindow {
    id: root
    required property var service
    layerName: "dofs-notification-center"
    initialFocus: null // CenterPanel focuses its search after resetting history.
    CenterPanel {
        anchors.fill: parent
        service: root.service
        palette: root.palette
        opened: root.opened
        onCloseRequested: root.host.close()
    }
}
