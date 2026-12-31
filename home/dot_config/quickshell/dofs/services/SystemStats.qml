import QtQuick
import Quickshell
import Quickshell.Io

// One sampler shared by monitoring, brightness and the bar status IPC.
Scope {
    id: root
    required property var commands
    property var stats: ({})
    property bool statsConnected: false
    property bool statsTimedOut: false
    function brightness(delta) {
        var current = root.stats.brightness;
        if (typeof current === "number")
            // React like the native audio node: show the expected step now and
            // let the stats sampler confirm the real value (its floor is 5%).
            root.stats = Object.assign({}, root.stats,
                {brightness: Math.max(delta > 0 ? 0 : 5, Math.min(100, Math.round(current) + (delta > 0 ? 5 : -5)))});
        if (delta > 0) commands.run(["brightnessctl", "set", "+5%"]);
        else commands.run(["sh", "-c", "max=$(brightnessctl max) || exit; current=$(brightnessctl get) || exit; min=$((max * 5 / 100)); new=$((current - max * 5 / 100)); [ \"$new\" -ge \"$min\" ] || new=$min; brightnessctl set \"$new\""]);
    }
    Process {
        id: statsProcess
        command: ["python3", "-u", decodeURIComponent(Qt.resolvedUrl("system-stats.py").toString().replace(/^file:\/\//, ""))]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try { root.stats = JSON.parse(line); root.statsConnected = true; root.statsTimedOut = false; statsDeadline.restart(); }
                catch (e) { console.warn("System stats:", e); }
            }
        }
        onStarted: statsDeadline.restart()
        onExited: { statsDeadline.stop(); root.stats = {}; root.statsConnected = false; statsRestart.restart(); }
    }
    Timer { id: statsDeadline; interval: 10000; onTriggered: { root.statsTimedOut = true; statsProcess.running = false; } }
    Timer { id: statsRestart; interval: 5000; onTriggered: statsProcess.running = true }
}
