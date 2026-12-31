import QtQuick
import "../components"
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var colors
    required property var service
    readonly property var network: service.network
    readonly property var devices: (network.devices || []).filter(d => !d.interface.startsWith("dofs-ap"))
    readonly property bool ready: service.ready && !service.busy
    readonly property var nearby: (network.networks || []).filter(n => !n.active)
    readonly property bool sharing: !!network.hotspots?.length
    readonly property bool canScan: devices.some(d => !(network.hotspots || []).some(h => h.interface === d.interface))
    property var selected: null
    spacing: 14
    function cancel() {
        selected = null;
        password.text = "";
        reveal.checked = false;
    }
    Connections {
        target: root.service
        function onCompleted(action) {
            if (action === "connect-wifi" || action === "wifi-power") root.cancel();
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Detail {
            colors: root.colors
            title: "Wi-Fi"
            subtitle: root.network.error || (!root.devices.length ? "No adapter found" :
                root.sharing ? "Stop the hotspot before turning off Wi-Fi." : root.network.enabled ? "On" : "Off")
        }
        PanelButton {
            colors: root.colors
            enabled: root.ready && root.devices.length > 0 && !root.sharing
            text: root.network.enabled ? "Turn off" : "Turn on"
            primary: !root.network.enabled
            onClicked: root.service.request("wifi-power", {enabled: !root.network.enabled})
        }
    }
    Repeater {
        model: root.network.enabled ? root.devices.filter(d => (d.connection || d.state === 120)
            && !(root.network.hotspots || []).some(h => h.interface === d.interface)) : []
        delegate: Rectangle {
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: current.implicitHeight + 26
            color: Qt.alpha(root.colors.surface, 0.45)
            Detail {
                id: current
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
                colors: root.colors
                title: parent.modelData.connection || parent.modelData.interface
                connected: parent.modelData.state === 100
                subtitle: [parent.modelData.status, parent.modelData.interface, parent.modelData.address].filter(Boolean).join(" · ")
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: !!root.network.enabled
        spacing: 10
        RowLayout {
            Detail {
                colors: root.colors
                title: root.selected ? root.selected.ssid : "Available networks"
                subtitle: root.selected ? root.selected.security : ""
            }
            PanelButton {
                colors: root.colors
                text: root.selected ? "Cancel" : "Scan"
                enabled: root.ready && (!!root.selected || root.canScan)
                onClicked: root.selected ? root.cancel() : root.service.request("scan-wifi")
            }
        }
        RowLayout {
            visible: !!root.selected && root.selected.security !== "Open"
            Field {
                id: password
                colors: root.colors
                Layout.fillWidth: true
                placeholderText: "Password · blank to use saved"
                echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                onAccepted: if (connectButton.enabled) connectButton.clicked()
            }
            PanelButton {
                id: reveal
                colors: root.colors
                checkable: true
                text: checked ? "Hide" : "Show"
            }
        }
        PanelButton {
            id: connectButton
            Layout.fillWidth: true
            visible: !!root.selected
            enabled: root.ready && visible
            primary: true
            colors: root.colors
            text: "Connect"
            onClicked: root.service.request("connect-wifi", {ap: root.selected.path, device: root.selected.device, password: password.text})
        }
        Text {
            Layout.fillWidth: true
            visible: !root.selected && !root.nearby.length
            text: !root.canScan ? "Stop sharing to scan on the hotspot adapter." : "No other networks found. Scan again nearby."
            color: root.colors.muted
            wrapMode: Text.Wrap
        }
        Repeater {
            model: root.selected ? [] : root.nearby
            delegate: Button {
                id: row
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 54
                horizontalPadding: 10
                enabled: root.ready
                Accessible.name: modelData.ssid + ", " + modelData.security
                background: Rectangle {
                    color: row.hovered || row.visualFocus ? root.colors.surface : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 14
                    Row {
                        spacing: 2
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: 3
                                height: 5 + index * 4
                                y: 17 - height
                                color: row.modelData.signal > index * 25 ? root.colors.accent : root.colors.border
                            }
                        }
                    }
                    Detail {
                        colors: root.colors
                        title: row.modelData.ssid
                        subtitle: row.modelData.security + (root.devices.length > 1 ? " · " + row.modelData.interface : "")
                    }
                    Text { text: row.modelData.signal + "%"; color: root.colors.muted; font.pixelSize: 12 }
                }
                onClicked: {
                    root.selected = modelData;
                    if (password.visible) password.forceActiveFocus();
                    else connectButton.forceActiveFocus();
                }
            }
        }
    }
}
