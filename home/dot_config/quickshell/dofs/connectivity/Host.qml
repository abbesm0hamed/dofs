import "../components"

SheetHost {
    id: root
    property string tab: "wifi"
    property alias service: connectivity
    onPreparing: section => {
        tab = ["wifi", "hotspot", "bluetooth"].includes(section) ? section : "wifi";
    }
    Service { id: connectivity; active: root.opened }
    Panel {
        host: root
        service: connectivity
        tab: root.tab
        onTabRequested: section => root.tab = section
    }
}
