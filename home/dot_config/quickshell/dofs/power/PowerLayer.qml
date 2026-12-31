import "../bar"
import "../components"
import "../layers"

WidgetLayer {
    id: root
    key: "power"
    actions: [{name: "Power menu", description: "Lock, logout, suspend, reboot, shutdown",
        icon: "system-shutdown", keywords: "power off reboot suspend log out"}]
    required property SheetController controller
    toggleFromShortcut: true
    sheet: Panel { controller: root.controller }
    widget: WidgetButton {
        bar: root.bar
        icon: ""
        tooltip: "Power menu"
        onClicked: root.sheet.toggle()
    }
    SheetIpc { name: root.key; host: root.sheet }
}
