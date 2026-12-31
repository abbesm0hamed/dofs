import QtQuick
import Quickshell.Io
import "../bar"
import "../components"

WidgetLayer {
    id: root
    key: "visualizer"
    required property SheetHost mixer
    required property var commands
    property string bars: ""
    Process {
        command: ["python3", "-u", root.commands.configDir + "/quickshell/dofs/scripts/cava.py",
            "--bars", "5", "--framerate", "15", "--palette", "default"]
        running: root.enabled && !retry.running
        stdout: SplitParser { onRead: line => root.bars = line.replace(/<[^>]*>/g, "") }
        onExited: { root.bars = ""; if (root.enabled) retry.restart(); }
    }
    Timer { id: retry; interval: 10000 }
    widget: WidgetButton {
        bar: root.bar
        visible: !!root.bars
        width: visible ? implicitWidth : 0
        text: root.bars
        foreground: palette.accent
        tooltip: "Left: mixer · right: Cava terminal"
        onClicked: button => {
            if (button === Qt.RightButton) root.commands.terminal(["cava"]);
            else root.mixer.toggle();
        }
    }
}
