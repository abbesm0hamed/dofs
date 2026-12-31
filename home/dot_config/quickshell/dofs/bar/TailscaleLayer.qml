import Quickshell.Io

WidgetLayer {
    id: root
    key: "tailscale"
    required property var service
    required property var commands

    widget: TailscaleButton {
        bar: root.bar
        service: root.service
        onShowStatus: root.commands.run(["ghostty", "--wait-after-command=true", "-e", "tailscale", "status"])
    }
    IpcHandler {
        target: root.key
        function ping(): string { return "ready"; }
        function toggle(): void { root.service.toggle(); }
        function up(): void { root.service.up(); }
        function down(): void { root.service.down(); }
        function copy(): void { root.service.copyIp(); }
        function refresh(): void { root.service.refresh(); }
        function status(): string {
            const s = root.service;
            return JSON.stringify({value: s.value, busy: s.busy, error: s.error});
        }
    }
}
