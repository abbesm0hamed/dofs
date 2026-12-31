import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../notifications" as Notifications

PanelWindow {
    id: root
    required property var service
    required property var palette
    required property bool opened
    required property var targetScreen
    required property int barHeight
    required property string tab
    signal tabRequested(string section)
    signal closeRequested()
    screen: targetScreen
    visible: opened
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#33000000"
    WlrLayershell.namespace: "dofs-connectivity"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onTabChanged: {
        if (!service) return;
        service.hideHotspotPassword();
        service.error = "";
        scroll.contentItem.contentY = 0;
    }
    onOpenedChanged: if (!opened) scroll.contentItem.contentY = 0
    MouseArea { anchors.fill: parent; onClicked: root.closeRequested() }
    Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: root.barHeight + 8; rightMargin: 8 }
        height: Math.min(parent.height - root.barHeight - 16, content.implicitHeight + 36)
        width: Math.min(464, parent.width - 16)
        color: root.palette.background
        border.color: root.palette.border
        MouseArea { anchors.fill: parent }
        focus: true
        Keys.onEscapePressed: root.closeRequested()
        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16
            Notifications.PanelHeader {
                Layout.fillWidth: true
                palette: root.palette
                title: "Connections"
                onCloseRequested: root.closeRequested()
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                color: Qt.alpha(root.palette.surface, 0.48)
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    Repeater {
                        model: [{key:"wifi", title:"Wi-Fi"}, {key:"hotspot", title:"Hotspot"}, {key:"bluetooth", title:"Bluetooth"}]
                        delegate: PanelButton {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            colors: root.palette
                            text: modelData.title
                            quiet: true
                            primary: root.tab === modelData.key
                            onClicked: root.tabRequested(modelData.key)
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: !!text
                text: root.service.error || (!root.service.loaded ? "Loading connections…" : root.service.busy ?
                    ({"scan-wifi":"Scanning for networks…", "connect-wifi":"Connecting…", "start-hotspot":"Starting hotspot…",
                      "stop-hotspot":"Stopping hotspot…", "pair-bluetooth":"Pairing…"}[root.service.operation] || "Updating connections…") : "")
                textFormat: Text.PlainText
                font.pixelSize: 13
                wrapMode: Text.Wrap
                color: root.service.error ? root.palette.red : root.palette.muted
            }
            ColumnLayout {
                readonly property var prompt: root.service.pairing
                id: pairing
                visible: !!prompt
                Layout.fillWidth: true
                onPromptChanged: pin.text = ""
                Detail {
                    colors: root.palette
                    title: "Pair with " + (pairing.prompt?.name || "device")
                    subtitle: {
                        const p = pairing.prompt;
                        if (!p) return "";
                        if (p.method === "RequestConfirmation") return "Does this code match your device?   " + p.code;
                        if (/Display/.test(p.method)) return "Enter this code on your device: " + p.code;
                        return pin.visible ? "Enter the code shown on your device." : "Allow this device to pair?";
                    }
                }
                Field {
                    id: pin
                    Layout.fillWidth: true
                    colors: root.palette
                    visible: /RequestPinCode|RequestPasskey/.test(pairing.prompt?.method || "")
                    placeholderText: "PIN or passkey"
                }
                RowLayout {
                    visible: !!pairing.prompt?.id
                    PanelButton { colors: root.palette; primary: true; text: "Accept"; onClicked: root.service.respond(true, pin.text) }
                    PanelButton { colors: root.palette; text: "Reject"; onClicked: root.service.respond(false) }
                }
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: page.implicitHeight
                Layout.minimumHeight: 0
                clip: true
                contentWidth: availableWidth
                Loader {
                    id: page
                    width: scroll.availableWidth
                    active: root.opened && root.service.loaded
                    sourceComponent: root.tab === "hotspot" ? hotspot : root.tab === "bluetooth" ? bluetooth : wifi
                    Component { id: wifi; WifiPage { colors: root.palette; service: root.service } }
                    Component { id: hotspot; HotspotPage { colors: root.palette; service: root.service } }
                    Component { id: bluetooth; BluetoothPage { colors: root.palette; service: root.service } }
                }
            }
            PanelButton {
                visible: root.tab !== "bluetooth"
                Layout.fillWidth: true
                colors: root.palette
                text: "Advanced network settings"
                onClicked: { root.closeRequested(); Quickshell.execDetached(["nm-connection-editor"]); }
            }
        }
    }
}
