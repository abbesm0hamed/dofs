import QtQuick
import "../components"
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var colors
    required property var service
    readonly property var bt: service.bluetooth
    readonly property var adapters: bt.adapters || []
    readonly property bool blocked: (bt.radios || []).some(r => r.soft)
    readonly property bool hardBlocked: (bt.radios || []).some(r => r.hard)
    readonly property bool ready: service.ready && !service.busy
    readonly property var devices: (bt.devices || []).filter(d => adapters.some(a => a.enabled && a.path === d.adapter))
    property string removing: ""
    spacing: 16
    Detail {
        visible: root.blocked || root.hardBlocked || !root.adapters.length
        colors: root.colors
        title: "Bluetooth"
        subtitle: root.bt.error || (root.hardBlocked ? "Blocked by hardware or firmware." :
            root.blocked ? "Radio is turned off." : "No adapter found.")
    }
    PanelButton {
        visible: root.blocked && !root.hardBlocked
        enabled: root.ready
        colors: root.colors
        primary: true
        text: "Enable Bluetooth radio"
        onClicked: root.service.request("unblock-bluetooth")
    }
    Repeater {
        model: root.blocked || root.hardBlocked ? [] : root.adapters
        delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            Detail {
                colors: root.colors
                title: modelData.name
                subtitle: !modelData.enabled ? "Bluetooth off" : modelData.discovering ? "Scanning nearby…" : "Bluetooth on"
            }
            PanelButton {
                colors: root.colors
                text: modelData.discovering ? "Stop scan" : "Scan"
                visible: modelData.enabled
                enabled: root.ready
                onClicked: root.service.request(modelData.discovering ? "stop-bluetooth-scan" : "scan-bluetooth", {adapter: modelData.path})
            }
            PanelButton {
                colors: root.colors
                text: modelData.enabled ? "Turn off" : "Turn on"
                primary: !modelData.enabled
                enabled: root.ready
                onClicked: root.service.request("bluetooth-power", {adapter: modelData.path, enabled: !modelData.enabled})
            }
        }
    }
    Repeater {
        model: ["My devices", "Nearby devices"]
        delegate: ColumnLayout {
            id: group
            required property string modelData
            required property int index
            readonly property var entries: root.devices.filter(d => (d.connected || d.paired) === (index === 0))
            visible: entries.length > 0 || (index === 1 && root.adapters.some(a => a.enabled))
            Layout.fillWidth: true
            spacing: 14
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.colors.border }
            Detail {
                colors: root.colors
                title: group.modelData
                subtitle: group.entries.length ? "" : root.adapters.some(a => a.discovering) ? "Looking for devices…" : "Scan to find a new device."
            }
            Repeater {
                model: group.entries
                delegate: RowLayout {
                    id: row
                    required property var modelData
                    readonly property bool confirming: root.removing === modelData.path
                    Layout.fillWidth: true
                    Detail {
                        colors: root.colors
                        title: row.modelData.name
                        connected: row.modelData.connected && !row.confirming
                        subtitle: row.confirming ? "Forget this device?" :
                            (row.modelData.connected ? "Connected" : row.modelData.paired ? "Paired" : row.modelData.address)
                            + (row.modelData.battery != null ? " · " + row.modelData.battery + "%" : "")
                    }
                    PanelButton {
                        colors: root.colors
                        visible: row.modelData.paired
                        enabled: root.ready
                        quiet: true
                        text: row.confirming ? "Cancel" : "Forget"
                        onClicked: root.removing = row.confirming ? "" : row.modelData.path
                    }
                    PanelButton {
                        colors: root.colors
                        danger: row.confirming
                        enabled: root.ready
                        text: row.confirming ? "Forget" : row.modelData.connected ? "Disconnect" : row.modelData.paired ? "Connect" : "Pair"
                        onClicked: {
                            const action = row.confirming ? "forget" : row.modelData.connected ? "disconnect" : row.modelData.paired ? "connect" : "pair";
                            root.service.request(action + "-bluetooth", {device: row.modelData.path});
                            root.removing = "";
                        }
                    }
                }
            }
        }
    }
}
