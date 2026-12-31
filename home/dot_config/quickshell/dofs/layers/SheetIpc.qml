import Quickshell
import Quickshell.Io
import "../components"

Scope {
    id: root
    required property string name
    required property SheetHost host
    IpcHandler {
        target: root.name
        function open(): void { root.host.open(); }
        function close(): void { root.host.close(); }
        function toggle(): void { root.host.toggle(); }
    }
}
