import QtQuick
import Quickshell
import "../services"

Scope {
    id: root
    required property var notifications
    property bool shown: true
    signal openEntry(string entry)
    property alias service: sharedService
    property alias options: barSettings.config
    required property var palette
    readonly property string configError: barSettings.error || palette.error
    readonly property var paletteColors: palette.colors
    readonly property alias catalog: modules.entries
    Settings { id: barSettings; knownModules: Object.keys(modules.entries) }
    ModuleCatalog {
        id: modules
        settings: barSettings.config
        service: sharedService
        palette: root.palette
        onOpenEntry: entry => root.openEntry(entry)
    }
    BarService { id: sharedService; modules: barSettings.config.modules; notifications: root.notifications }
    Variants {
        model: Quickshell.screens.filter(s => !barSettings.config.outputs.length || barSettings.config.outputs.indexOf(s.name) >= 0)
        Bar {
            service: sharedService
            palette: root.palette
            settings: barSettings.config
            catalog: modules.entries
            shown: root.shown
            configError: root.configError
            onOpenEntry: entry => root.openEntry(entry)
        }
    }
}
