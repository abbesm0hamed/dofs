import Quickshell.Io
import "../components"
import "../layers"

Layer {
    id: root
    key: "wallpapers"
    actions: [{name: "Wallpaper picker", description: "Workspace and overview backdrop thumbnails",
        icon: "preferences-desktop-wallpaper", keywords: "background image blur overview"}]
    required property SheetController controller
    sheet: Host { id: picker; controller: root.controller }
    IpcHandler {
        target: "wallpaper"
        function ping(): string { return "ready"; }
        function open(): void { picker.open(); }
        function close(): void { picker.close(); }
        function toggle(): void { picker.toggle(); }
        function restore(): void { picker.service.apply(["--restore"]); }
        function status(): string {
            const s = picker.service;
            return JSON.stringify({opened: picker.opened, busy: s.busy,
                error: s.error || s.renderError, state: s.state, surfaces: s.surfaces});
        }
    }
}
