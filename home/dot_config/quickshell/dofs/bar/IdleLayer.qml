import Quickshell.Io

WidgetLayer {
    id: root
    key: "idle"
    required property var service
    widget: WidgetButton {
        bar: root.bar
        icon: root.service.inhibited ? "󰅶" : "󰾪"
        foreground: root.service.inhibited ? palette.accent : palette.text
        tooltip: "Idle locking: " + (root.service.inhibited ? "off · keeping awake" : "on")
            + "\nClick to toggle" + (root.service.error ? "\n" + root.service.error : "")
        onClicked: root.service.toggle()
    }
    IpcHandler {
        target: root.key
        function ping(): string { return "ready"; }
        function toggle(): void { root.service.toggle(); }
        function inhibited(): bool { return root.service.inhibited; }
        function status(): string {
            const s = root.service;
            return JSON.stringify({inhibited: s.inhibited, enabled: s.timersEnabled, error: s.error});
        }
    }
}
