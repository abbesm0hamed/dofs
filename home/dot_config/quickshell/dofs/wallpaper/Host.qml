import Quickshell
import "../components"

SheetHost {
    id: root
    property alias service: wallpapers
    onPreparing: wallpapers.scan()
    Service { id: wallpapers }
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            required property var modelData
            Surface {
                screen: modelData
                service: wallpapers
                roleName: "workspace"
                imageSource: wallpapers.state.workspaceUrl
                revision: wallpapers.state.revision
            }
            Surface {
                screen: modelData
                service: wallpapers
                roleName: "backdrop"
                imageSource: wallpapers.state.backdropUrl
                revision: wallpapers.state.revision
            }
        }
    }
    Panel { host: root; service: wallpapers }
}
