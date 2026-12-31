import QtQuick
import "../components"
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var colors
    required property var service
    readonly property var network: service.network
    readonly property var active: (network.hotspots || [])[0]
    readonly property var saved: network.savedHotspot || {}
    readonly property var devices: (network.devices || []).filter(d => d.canHotspot && !d.interface.startsWith("dofs-ap"))
    property string chosen: ""
    readonly property var device: devices.find(d => d.interface === (chosen || saved.interface)) || devices[0]
    readonly property bool ready: service.ready && !service.busy
    property bool editing: false
    readonly property bool showFields: editing || !saved.uuid
    readonly property bool replaces: !keep.checked && !!device?.connection
    readonly property string ssid: showFields ? nameField.text : saved.ssid || ""
    spacing: 16
    Connections {
        target: root.service
        function onCompleted(action) {
            if (action === "start-hotspot") root.resetEditor();
        }
    }
    function resetEditor() {
        editing = false;
        password.text = "";
        reveal.checked = false;
        service.hideHotspotPassword();
    }

    RowLayout {
        Layout.fillWidth: true
        Detail {
            colors: root.colors
            title: root.active?.ssid || root.saved.ssid || "Set up your hotspot"
            connected: !!root.active?.address
            subtitle: root.active ? (root.active.address ? "Sharing · " + root.active.interface + " · " + root.active.address : "Starting…")
                : root.saved.uuid ? "Off · Saved hotspot" : "Choose a name and password once."
        }
        PanelButton {
            visible: !root.active && !!root.saved.uuid
            colors: root.colors
            text: root.editing ? "Cancel" : "Edit"
            enabled: root.ready
            onClicked: {
                if (root.editing) root.resetEditor();
                else {
                    root.service.hideHotspotPassword();
                    nameField.text = root.saved.ssid;
                    root.editing = true;
                    nameField.forceActiveFocus();
                }
            }
        }
    }
    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.colors.border }
    RowLayout {
        visible: !!root.active || !root.showFields
        Layout.fillWidth: true
        Detail {
            colors: root.colors
            title: "Password"
            subtitle: root.service.hotspotPassword || "••••••••"
        }
        PanelButton {
            colors: root.colors
            enabled: root.ready
            Layout.preferredWidth: 72
            text: root.service.hotspotPassword ? "Hide" : "Show"
            onClicked: {
                if (root.service.hotspotPassword) root.service.hideHotspotPassword();
                else root.service.showHotspotPassword(root.active?.profile || root.saved.profile);
            }
        }
    }
    ColumnLayout {
        visible: !root.active
        Layout.fillWidth: true
        spacing: 14
        ColumnLayout {
            visible: root.showFields
            Layout.fillWidth: true
            spacing: 8
            Detail { colors: root.colors; title: "Network name" }
            Field {
                id: nameField
                colors: root.colors
                Layout.fillWidth: true
                placeholderText: "Hotspot name"
                maximumLength: 32
            }
            Detail { colors: root.colors; title: root.saved.uuid ? "New password" : "Password"; Layout.topMargin: 6 }
            RowLayout {
                Field {
                    id: password
                    colors: root.colors
                    Layout.fillWidth: true
                    maximumLength: 64
                    placeholderText: root.saved.uuid ? "Leave blank to keep saved password" : "At least 8 characters"
                    echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                }
                PanelButton {
                    id: reveal
                    colors: root.colors
                    checkable: true
                    text: checked ? "Hide" : "Show"
                }
            }
        }
        RowLayout {
            visible: !!root.device
            Detail {
                colors: root.colors
                title: "Wi-Fi adapter"
                subtitle: root.devices.length === 1 ? root.device.interface : ""
            }
            ComboBox {
                visible: root.devices.length > 1
                model: root.devices.map(d => d.interface)
                currentIndex: model.indexOf(root.device?.interface)
                onActivated: index => root.chosen = model[index]
                palette.text: root.colors.text
                palette.buttonText: root.colors.text
                palette.button: root.colors.surface
                palette.base: root.colors.surface
                palette.highlight: root.colors.accent
            }
        }
        Switch {
            id: keep
            visible: !!root.device?.connection
            checked: true
            text: "Keep my Wi-Fi connection"
            palette.windowText: root.colors.text
            palette.highlight: root.colors.accent
            leftPadding: 0
            indicator: Rectangle {
                implicitWidth: 34
                implicitHeight: 20
                y: (keep.height - height) / 2
                color: keep.checked ? root.colors.accent : root.colors.surface
                border.width: keep.visualFocus ? 1 : 0
                border.color: root.colors.text
                Rectangle {
                    x: keep.checked ? 17 : 3
                    y: 3
                    width: 14; height: 14
                    color: keep.checked ? root.colors.background : root.colors.text
                }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: !!text
            text: root.network.error || (!root.device ? "No hotspot adapter available." :
                !root.network.enabled ? "Turn on Wi-Fi to share your connection." :
                root.replaces ? "Starting will disconnect " + root.device.connection + ". Use Ethernet or USB for internet access." :
                root.device.connection ? "Sharing on the same adapter may require administrator approval." : "")
            color: root.replaces ? root.colors.yellow : root.colors.muted
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: 13
        }
    }
    PanelButton {
        Layout.fillWidth: true
        implicitHeight: 40
        colors: root.colors
        primary: !root.active
        danger: !!root.active
        text: root.active ? "Stop hotspot" : !root.network.enabled ? "Turn on Wi-Fi"
            : root.replaces ? "Disconnect Wi-Fi and start hotspot" : root.showFields ? "Save and start hotspot" : "Start hotspot"
        enabled: root.ready && (!!root.active || (!!root.device && (!root.network.enabled ||
            (root.ssid.trim().length > 0 && (password.text.length >= 8 || (!!root.saved.uuid && !password.text))))))
        onClicked: {
            root.service.hideHotspotPassword();
            if (root.active) root.service.request("stop-hotspot", {active: root.active.active});
            else if (!root.network.enabled) root.service.request("wifi-power", {enabled: true});
            else root.service.request("start-hotspot", {device: root.device.path, ssid: root.ssid,
                savedUuid: root.saved.uuid, password: password.text, keepConnection: keep.checked});
        }
    }
}
