import QtQuick
import Quickshell.Io
import "../bar"
import "../components"

WidgetLayer {
    id: root
    key: "notifications"
    actions: [{name: "Notification center", description: "History, messages and do not disturb",
        icon: "preferences-system-notifications", keywords: "alerts history messages"}]
    required property SheetController controller
    readonly property alias service: center.service
    toggleFromShortcut: true
    sheet: Host { id: center; controller: root.controller }
    widget: WidgetButton {
        bar: root.bar
        icon: root.service.dnd ? "󰂛" : "󰂞"
        text: root.service.unreadCount ? String(root.service.unreadCount) : ""
        foreground: root.service.unreadCount ? palette.accent : palette.text
        tooltip: root.service.error || root.service.unreadCount + " unread · Left: history · right: do not disturb (" + (root.service.dnd ? "on" : "off") + ")"
        onClicked: button => {
            if (button === Qt.RightButton) root.service.toggleDnd();
            else if (button === Qt.LeftButton) center.toggle();
        }
    }
    IpcHandler {
        target: root.key
        function ping(): string { return "ready"; }
        function open(): void { center.open(); }
        function close(): void { center.close(); }
        function toggle(): void { center.toggle(); }
        function toggleDnd(): void { root.service.toggleDnd(); }
        function dnd(): bool { return root.service.dnd; }
        function dismissPopups(): void { root.service.dismissPopups(); }
        function markRead(): void { root.service.markRead(); }
        function clear(): void { root.service.clear(); }
        function status(): string {
            const s = root.service;
            return JSON.stringify({opened: center.opened, dnd: s.dnd, unread: s.unreadCount,
                count: s.entries.length, loaded: s.loaded, error: s.error});
        }
    }
}
