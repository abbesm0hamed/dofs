import QtQuick
import Quickshell
import Quickshell.Io

// Shared Tailscale status and actions for the bar and IPC. One bounded status
// snapshot is polled for all outputs; actions run one at a time.
Scope {
    id: root
    property bool enabled: true
    property bool busy: false
    property string actionError: ""
    readonly property var value: status.value
    readonly property string error: actionError || status.error
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string statusScript: configDir + "/quickshell/dofs/scripts/tailscale-status.sh"
    readonly property string actionScript: configDir + "/quickshell/dofs/scripts/tailscale-action.sh"

    function refresh() {
        if (enabled) status.refresh();
    }
    function notify(message, critical) {
        var args = ["timeout", "3s", "notify-send", "--app-name=dofs", "--icon=network-vpn"];
        if (critical) args.push("--urgency=critical");
        args.push("Tailscale", message);
        Quickshell.execDetached(args);
    }
    function runAction(args) {
        if (!enabled || busy) return;
        actionError = "";
        errorClear.stop();
        busy = true;
        action.command = ["timeout", "--kill-after=1s", "40s", "bash", actionScript].concat(args);
        action.running = true;
    }
    function toggle() {
        var data = value || {};
        var state = data.state || "";
        if (data.available === false) return;
        if (!["running", "stopped", "needslogin", "needsmachineauth", "noauth"].includes(state)) {
            refresh();
            return;
        }
        runAction(["toggle", state]);
    }
    function dashboard() { runAction(["dashboard"]); }
    function up() { runAction(["up"]); }
    function down() { runAction(["down"]); }
    function copyIp() {
        var data = value || {};
        var ip = data.ipv4 || data.ipv6 || "";
        if (!ip) { notify("No Tailscale IP available", true); return; }
        runAction(["copy", ip]);
    }
    onEnabledChanged: {
        if (!enabled) {
            busy = false;
            action.running = false;
            actionError = "";
            errorClear.stop();
        }
    }

    CommandStatus {
        id: status
        enabled: root.enabled
        command: ["bash", root.statusScript]
        interval: 10000
        timeout: 6000
    }
    Process {
        id: action
        stdout: StdioCollector { id: actionOutput }
        stderr: StdioCollector { id: actionFailure }
        onExited: (code, exitStatus) => {
            root.busy = false;
            if (!root.enabled) return;
            status.refresh();
            var ok = code === 0 && exitStatus === 0;
            var message = (ok ? actionOutput.text.trim() : actionFailure.text.trim()) || "Tailscale command failed";
            if (ok) {
                if (message) root.notify(message, false);
            } else {
                root.actionError = message;
                errorClear.restart();
                root.notify(message, true);
            }
        }
    }
    Timer {
        id: errorClear
        interval: 10000
        onTriggered: root.actionError = ""
    }
}
