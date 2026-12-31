import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"

SheetHost {
    id: root
    property string message: ""
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    onPreparing: {
        message = "";
        scan.running = true;
    }
    function choose(index) {
        if (apply.running || scan.running || index < 0 || index >= list.count) return;
        const name = list.model[index].name;
        message = "Applying " + name + "…";
        apply.command = ["bash", configDir + "/niri/scripts/set-theme.sh", "--from-picker", name];
        apply.running = true;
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

    SheetWindow {
        host: root
        layerName: "dofs-theme-picker"
        initialFocus: list
        preferredHeight: 144 + Math.min(5, list.count) * 94
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16
            PanelHeader {
                Layout.fillWidth: true
                palette: root.palette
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
                delegate: Rectangle {
                    id: tile
                    required property int index
                    required property var modelData
                    readonly property var colors: modelData.colors
                    width: list.width
                    height: 88
                    color: colors.background || root.palette.background
                    readonly property color outline: colors.selectedBorder || colors.accent || root.palette.selectedBorder
                    border.color: ListView.isCurrentItem ? outline
                        : hover.hovered ? Qt.alpha(outline, colors.selectedBorder ? 0.6 : 1) : root.palette.border
                    border.width: ListView.isCurrentItem && !colors.selectedBorder ? 2 : 1
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { list.currentIndex = tile.index; root.choose(tile.index); } }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: Math.min(130, tile.width * 0.32)
                            Layout.fillHeight: true
                            color: tile.colors.surface || root.palette.surface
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
                                color: tile.colors.text || root.palette.text
                                elide: Text.ElideRight
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: tile.modelData.filename || "Keeps current wallpaper"
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                color: tile.colors.muted || root.palette.muted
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
                                        color: tile.colors[modelData] || root.palette[modelData]
                                        border.color: Qt.alpha(tile.colors.text || root.palette.text, 0.2)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                color: root.palette.muted
                elide: Text.ElideRight
                text: root.message || "↑ ↓  Browse     Enter  Apply     Esc  Close"
            }
        }
    }
}
