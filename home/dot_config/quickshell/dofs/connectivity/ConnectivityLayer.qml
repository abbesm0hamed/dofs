import QtQuick
import Quickshell.Io
import Quickshell.Bluetooth
import "../bar"
import "../components"
import "../services"

WidgetLayer {
    id: root
    key: "connectivity"
    required property SheetController controller
    sheet: Host { id: connections; controller: root.controller }
    sections: ({network: "wifi", wifi: "wifi", bluetooth: "bluetooth", hotspot: "hotspot"})
    actions: [
        {id: "network", name: "Network settings", description: "Nearby Wi-Fi, connection status and hotspot",
            icon: "preferences-system-network", keywords: "wifi ethernet internet"},
        {id: "bluetooth", name: "Bluetooth settings", description: "Manage Bluetooth devices",
            icon: "preferences-system-bluetooth", keywords: "headphones pairing"},
        {id: "hotspot", name: "Mobile hotspot", description: "Share this computer’s internet over Wi-Fi",
            icon: "network-wireless", keywords: "tether share wifi password"}
    ]
    CommandStatus {
        id: network
        enabled: root.enabled
        command: ["nmcli", "--terse", "--fields", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"]
        interval: 10000
        json: false
    }
    widget: Row {
        height: root.bar.settings.height
        WidgetButton {
            bar: root.bar
            readonly property var adapter: Bluetooth.defaultAdapter
            icon: adapter && adapter.enabled ? "󰂯" : "󰂲"
            tooltip: adapter ? adapter.name + (adapter.enabled ? " · on" : " · off") + "\nLeft: devices · right: toggle power" : "Bluetooth adapter unavailable"
            onClicked: button => {
                if (button === Qt.RightButton && adapter) adapter.enabled = !adapter.enabled;
                else connections.open("bluetooth");
            }
        }
        WidgetButton {
            bar: root.bar
            readonly property string status: network.value.text || ""
            readonly property bool connected: /:connected:/.test(status)
            icon: connected ? (/:wifi:connected:/.test(status) ? "󰤨" : "󰛳") : "󰤭"
            tooltip: network.error || status || "Network unavailable"
            onClicked: connections.open("wifi")
        }
    }
    IpcHandler {
        target: root.key
        function ping(): string { return "ready"; }
        function open(section: string): void { connections.open(section); }
        function close(): void { connections.close(); }
        function status(): string {
            const s = connections.service;
            return JSON.stringify({opened: connections.opened, tab: connections.tab,
                ready: s.ready, busy: s.busy, error: s.error});
        }
    }
}
