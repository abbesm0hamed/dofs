import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property var niri
    required property var idle
    required property var sampler
    required property var palette
    required property var catalog
    required property Settings settings
    property bool shown: true
    signal openEntry(string entry)
    signal refresh()
    readonly property var options: settings.config
    readonly property string configError: settings.error || palette.error
    readonly property var paletteColors: palette.colors

    IpcHandler {
        target: "bar"
        function ping(): string { return "ready"; }
        function toggle(): void { root.shown = !root.shown; }
        function show(): void { root.shown = true; }
        function hide(): void { root.shown = false; }
        function refresh(): void { root.refresh(); }
        function status(): string {
            return JSON.stringify({shown: root.shown, niri: root.niri.connected,
                workspaces: root.niri.state.workspaces, stats: root.sampler.stats,
                options: root.options, theme: root.paletteColors, configError: root.configError});
        }
    }

    Variants {
        model: Quickshell.screens.filter(s => !root.options.outputs.length || root.options.outputs.indexOf(s.name) >= 0)
        Bar {
            niri: root.niri
            idle: root.idle
            palette: root.palette
            settings: root.options
            catalog: root.catalog
            shown: root.shown
            configError: root.configError
            onOpenEntry: entry => root.openEntry(entry)
        }
    }
}
