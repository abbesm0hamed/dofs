import "../components"
import "../layers"

Layer {
    id: root
    key: "themes"
    actions: [{name: "Theme picker", description: "Preview and switch session palettes",
        icon: "preferences-desktop-display", keywords: "colors theme switch"}]
    required property SheetController controller
    toggleFromShortcut: true
    sheet: Picker { controller: root.controller }
    SheetIpc { name: root.key; host: root.sheet }
}
