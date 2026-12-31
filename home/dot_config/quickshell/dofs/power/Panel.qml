import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"

SheetHost {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    onPreparing: {
        list.model = [];
        provider.running = true;
    }
    function activate(index) {
        if (!surfaceReady || index < 0 || index >= list.count) return;
        const command = list.model[index].command;
        close();
        Quickshell.execDetached(command);
    }
    Process {
        id: provider
        command: ["bash", root.configDir + "/quickshell/dofs/scripts/power-menu.sh"]
        stdout: StdioCollector { id: output }
        onExited: code => {
            if (code === 0 && output.text.trim()) {
                list.model = output.text.trim().split("\n").map(line => JSON.parse(line));
                list.currentIndex = 0;
            }
        }
    }
    SheetWindow {
        host: root
        layerName: "dofs-power-menu"
        initialFocus: list
        preferredHeight: 146 + list.count * 62
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16
            PanelHeader {
                Layout.fillWidth: true
                palette: root.palette
                title: "Power menu"
                subtitle: "Session and system controls"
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
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.activate(currentIndex); }
                Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.activate(currentIndex); }
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData
                    width: list.width
                    height: 56
                    color: hover.hovered || ListView.isCurrentItem ? root.palette.surface : root.palette.background
                    border.color: ListView.isCurrentItem ? root.palette.selectedBorder : root.palette.border
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.activate(row.index) }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 12
                        Image {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            source: row.modelData.icon === "system-suspend"
                                ? Qt.resolvedUrl("suspend.svg") : Quickshell.iconPath(row.modelData.icon)
                            fillMode: Image.PreserveAspectFit
                        }
                        Detail {
                            colors: root.palette
                            title: row.modelData.name
                            subtitle: row.modelData.description
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                color: root.palette.muted
                text: provider.running ? "Loading actions…" : !list.count ? "Could not load power actions."
                    : "↑ ↓  Browse     Enter  Run     Esc  Close"
            }
        }
    }
}
