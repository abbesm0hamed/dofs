import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../bar" as Bar
import "../connectivity" as Connectivity
import "../notifications" as Notifications
import "../services"

PanelWindow {
    id: root
    required property int barHeight
    property bool opened: false
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    signal opening()
    function open() {
        if (opened) return;
        opening();
        opened = true;
        list.model = [];
        provider.running = true;
        focusQuery.requestFocusedOutput();
    }
    function close() { opened = false; visible = false; }
    function toggle() { if (opened) close(); else open(); }
    function activate(index) {
        if (!visible || index < 0 || index >= list.count) return;
        const command = list.model[index].command;
        close();
        Quickshell.execDetached(command);
    }
    visible: false
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#33000000"
    WlrLayershell.namespace: "dofs-power-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Bar.BarPalette { id: colors }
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
    MouseArea { anchors.fill: parent; onClicked: root.close() }
    Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: root.barHeight + 8; rightMargin: 8 }
        width: Math.min(464, parent.width - 16)
        height: Math.min(146 + list.count * 62, parent.height - root.barHeight - 16)
        color: colors.background
        border.color: colors.border
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16
            Notifications.PanelHeader {
                Layout.fillWidth: true
                palette: colors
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
                Keys.onEscapePressed: root.close()
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.activate(currentIndex); }
                Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.activate(currentIndex); }
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData
                    width: list.width
                    height: 56
                    color: hover.hovered || ListView.isCurrentItem ? colors.surface : colors.background
                    border.color: ListView.isCurrentItem ? colors.accent : colors.border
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
                        Connectivity.Detail {
                            colors: rootColors
                            title: row.modelData.name
                            subtitle: row.modelData.description
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                color: colors.muted
                text: provider.running ? "Loading actions…" : !list.count ? "Could not load power actions."
                    : "↑ ↓  Browse     Enter  Run     Esc  Close"
            }
        }
    }
    readonly property var rootColors: colors
}
