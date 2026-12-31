import "../components"

SheetHost {
    id: root
    property string tab: "output"
    property alias service: audio
    onPreparing: section => {
        tab = ["output", "input", "apps", "profiles"].includes(section) ? section : "output";
    }
    Service { id: audio; active: root.opened }
    Panel {
        host: root
        service: audio
        tab: root.tab
        onTabRequested: section => root.tab = section
    }
}
