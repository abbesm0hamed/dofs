import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property var host
    required property var modelData
    screen: modelData
    visible: host.stateLoaded && host.shown
    readonly property var settings: host.options
    readonly property var palette: host.palette
    readonly property int tileSize: settings.iconSize + 2 * settings.padding
    readonly property int tileHeight: Math.max(tileSize, settings.iconSize + 10) + 4
    anchors.bottom: true
    margins.bottom: settings.margin
    implicitWidth: row.implicitWidth + 12
    implicitHeight: tileHeight + 8
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "dofs-dock"
    focusable: false
    mask: Region { item: row }

    // Change the blur on the existing surface so icons and pointer focus survive.
    readonly property Region glassRegion: Region { item: glass; radius: glass.radius }
    BackgroundEffect.blurRegion: host.backgroundShown ? glassRegion : null

    Rectangle {
        id: glass
        anchors.fill: parent
        opacity: root.host.backgroundShown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        radius: 12
        border.color: Qt.alpha(root.palette.text, 0.09)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.palette.surface, 0.42) }
            GradientStop { position: 1; color: Qt.alpha(root.palette.background, 0.32) }
        }
    }

    DockTip { id: tooltip; palette: root.palette }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.settings.spacing
        Repeater {
            model: root.host.entries
            delegate: DockItem {
                palette: root.palette
                settings: root.settings
                targetScreen: root.screen
                backgroundShown: root.host.backgroundShown
                tileSize: root.tileSize
                height: root.tileHeight
                tip: tooltip
            }
        }
        DockSwitch {
            height: root.tileHeight
            palette: root.palette
            checked: root.host.backgroundShown
            tip: tooltip
            onToggled: root.host.toggleBackground()
        }
    }
}
