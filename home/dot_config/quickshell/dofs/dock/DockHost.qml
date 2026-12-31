import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property bool shown: true
    property bool backgroundShown: true
    property bool stateLoaded: false
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dofs/dock.json"
    property alias options: dockSettings.config
    required property var palette
    readonly property var paletteColors: palette.colors
    readonly property string configError: dockSettings.error
    readonly property alias entries: apps.entries

    function persist() {
        if (!stateLoaded || writer.running) return;
        writer.snapshot = state;
        writer.command = ["sh", "-c", "mkdir -p -- \"$(dirname -- \"$2\")\" && printf '%s\\n' \"$1\" > \"$2.tmp\" && mv -f -- \"$2.tmp\" \"$2\"",
            "sh", writer.snapshot, statePath];
        writer.running = true;
    }

    readonly property string state: JSON.stringify({shown, backgroundShown})
    onStateChanged: persist()
    function toggleBackground() { backgroundShown = !backgroundShown; }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false
        onLoaded: {
            try {
                var saved = JSON.parse(text());
                if (typeof saved.shown === "boolean") root.shown = saved.shown;
                if (typeof saved.backgroundShown === "boolean") root.backgroundShown = saved.backgroundShown;
            } catch (e) { console.warn("Dock state:", e); }
            root.stateLoaded = true;
        }
        onLoadFailed: root.stateLoaded = true
    }

    Process {
        id: writer
        property string snapshot
        // Coalesce rapid toggles without losing the last change.
        onExited: if (snapshot !== root.state) root.persist()
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim()) console.warn("Dock state:", text.trim());
            }
        }
    }

    IpcHandler {
        target: "dock"
        function ping(): string { return "ready"; }
        function toggle(): void { root.shown = !root.shown; }
        function toggleBackground(): void { root.toggleBackground(); }
        function show(): void { root.shown = true; }
        function hide(): void { root.shown = false; }
        function status(): string {
            return JSON.stringify({shown: root.shown, backgroundShown: root.backgroundShown, error: root.configError,
                options: root.options, palette: root.paletteColors});
        }
    }

    DockSettings { id: dockSettings }
    DockModel { id: apps; settings: root.options }
    Variants {
        model: Quickshell.env("DOFS_DOCK_TEST") === "1" ? [] : Quickshell.screens.filter(
            s => !root.options.outputs.length || root.options.outputs.includes(s.name))
        Dock { host: root }
    }
}
