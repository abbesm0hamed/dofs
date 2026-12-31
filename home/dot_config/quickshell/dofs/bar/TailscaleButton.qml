import QtQuick

WidgetButton {
    id: tailscaleButton
    required property var service
    signal showStatus()
    readonly property var data: tailscaleButton.service.value || {}
    readonly property string state: data.state || ""
    readonly property bool needsLogin: state === "needslogin" || state === "needsmachineauth" || state === "noauth"
    readonly property bool transitional: state === "starting" || state === "stopping" || state === "nostate"
    function stateLabel(value) {
        switch (value) {
        case "running": return "Connected";
        case "stopped": return "Disconnected";
        case "starting": return "Starting";
        case "stopping": return "Stopping";
        case "needslogin": return "Needs login";
        case "needsmachineauth": return "Needs approval";
        case "noauth": return "Needs login";
        case "nostate": return "Not started";
        case "unavailable": return "Unavailable";
        default: return value ? value.charAt(0).toUpperCase() + value.slice(1) : "Unknown";
        }
    }
    function tip() {
        var lines = ["Tailscale · " + stateLabel(state)];
        if (state === "unavailable") {
            lines.push(data.error || "Could not read Tailscale status");
            lines.push("Check that tailscaled is running.");
            return lines.join("\n");
        }
        if (data.dnsName) lines.push(data.dnsName);
        else if (data.hostname) lines.push(data.hostname);
        if (data.ipv4) lines.push(data.ipv4);
        if (data.ipv6) lines.push(data.ipv6);
        if (data.exitNode) lines.push("Exit node: " + data.exitNode);
        if (data.peersTotal !== undefined) {
            var peers = "Peers: " + (data.peersOnline || 0) + " / " + (data.peersTotal || 0) + " online";
            if (data.onlinePeers && data.onlinePeers.length)
                peers += "\n" + data.onlinePeers.join(", ")
                    + ((data.peersOnline || 0) > data.onlinePeers.length ? " …" : "");
            lines.push(peers);
        }
        if (data.health && data.health.length) lines.push("Warning: " + data.health.join("\n"));
        if (tailscaleButton.service.actionError) lines.push(tailscaleButton.service.actionError);
        if (tailscaleButton.service.busy) lines.push("Working…");
        if (needsLogin) lines.push("Left: sign in · middle: peer status");
        else lines.push("Left: dashboard · right: copy IP · middle: peer status");
        return lines.join("\n");
    }
    visible: data.available !== false && !!state
    width: visible ? implicitWidth : 0
    iconComponent: Component {
        TailscaleLogo {
            loading: tailscaleButton.transitional
            // Deepen the status dots on light bars so the pattern stands out.
            activeColor: tailscaleButton.palette.background.hslLightness > 0.5
                ? Qt.darker(tailscaleButton.contentColor, 1.55) : tailscaleButton.contentColor
            inactiveColor: tailscaleButton.palette.muted
            size: tailscaleButton.iconSize
        }
    }
    foreground: state === "running" ? tailscaleButton.palette.green
        : transitional ? tailscaleButton.palette.yellow : tailscaleButton.palette.red
    tooltip: tip()
    onClicked: button => {
        if (button === Qt.LeftButton) tailscaleButton.service.dashboard();
        else if (button === Qt.RightButton) tailscaleButton.service.copyIp();
        else if (button === Qt.MiddleButton) tailscaleButton.showStatus();
    }
}
