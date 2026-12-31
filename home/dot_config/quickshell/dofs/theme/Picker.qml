import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../bar" as Bar
import "../services"
import "../notifications" as Notifications

PanelWindow {
    id: root
    property bool opened: false
    required property int barHeight
    property string message: ""
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    signal opening()
    function open() {
        opening();
        message = "";
        opened = true;
        scan.running = true;
        focusQuery.requestFocusedOutput();
    }
    function close() { opened = false; visible = false; }
    function toggle() { if (opened) close(); else open(); }
    function choose(index) {
        if (apply.running || scan.running || index < 0 || index >= list.count) return;
        const name = list.model[index].name;
        message = "Applying " + name + "…";
        apply.command = ["bash", configDir + "/niri/scripts/set-theme.sh", "--from-picker", name];
        apply.running = true;
    }
    visible: false
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#33000000"
    WlrLayershell.namespace: "dofs-theme-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Bar.BarPalette { id: shellColors }
    NiriService {
        id: focusQuery
        onFocusedOutput: name => {
            if (!root.opened) return;
            root.screen = Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0];
            root.visible = true;
            list.forceActiveFocus();
        }
    }
    Process {
        id: scan
        command: ["python3", root.configDir + "/quickshell/dofs/theme/catalog.py"]
        stdout: StdioCollector { id: catalog }
        onExited: code => {
            list.model = code === 0 ? JSON.parse(catalog.text) : [];
            list.currentIndex = list.count ? Math.max(0, list.model.findIndex(t => t.active)) : -1;
            if (!list.count) root.message = code === 0 ? "No installed themes." : "Could not read installed themes.";
        }
    }
    Process {
        id: apply
        stderr: StdioCollector { id: failure }
        onExited: code => {
            if (code === 0) root.close();
            else root.message = failure.text.trim() || "Could not apply theme.";
        }
    }

    MouseArea { anchors.fill: parent; onClicked: root.close() }
    Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: root.barHeight + 8; rightMargin: 8 }
        width: Math.min(464, parent.width - 16)
        height: Math.min(144 + Math.min(5, list.count) * 94, parent.height - root.barHeight - 16)
        color: shellColors.background
        border.color: shellColors.border
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16
            Notifications.PanelHeader {
                Layout.fillWidth: true
                palette: shellColors
                title: "Session themes"
                subtitle: "Workspace wallpaper and shell palette"
                onCloseRequested: root.close()
            }
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: []
                clip: true
                spacing: 6
                keyNavigationEnabled: true
                Keys.onReturnPressed: root.choose(currentIndex)
                Keys.onEnterPressed: root.choose(currentIndex)
                Keys.onEscapePressed: root.close()
                delegate: Rectangle {
                    id: tile
                    required property int index
                    required property var modelData
                    readonly property var colors: modelData.colors
                    width: list.width
                    height: 88
                    color: colors.background || shellColors.background
                    border.color: ListView.isCurrentItem || hover.hovered ? (colors.accent || shellColors.accent) : shellColors.border
                    border.width: ListView.isCurrentItem ? 2 : 1
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { list.currentIndex = tile.index; root.choose(tile.index); } }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: Math.min(130, tile.width * 0.32)
                            Layout.fillHeight: true
                            color: tile.colors.surface || shellColors.surface
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: tile.modelData.wallpaper
                                sourceSize.width: 320
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Text {
                                Layout.fillWidth: true
                                text: tile.modelData.name + (tile.modelData.active ? "  ·  Active" : "")
                                textFormat: Text.PlainText
                                color: tile.colors.text || shellColors.text
                                elide: Text.ElideRight
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: tile.modelData.filename || "Keeps current wallpaper"
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                color: tile.colors.muted || shellColors.muted
                                font.pixelSize: 12
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Repeater {
                                    model: ["background", "surface", "border", "muted", "text", "accent", "green", "yellow", "red"]
                                    Rectangle {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        implicitHeight: 12
                                        color: tile.colors[modelData] || shellColors[modelData]
                                        border.color: Qt.alpha(tile.colors.text || shellColors.text, 0.2)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                color: shellColors.muted
                elide: Text.ElideRight
                text: root.message || "↑ ↓  Browse     Enter  Apply     Esc  Close"
            }
        }
    }
}
