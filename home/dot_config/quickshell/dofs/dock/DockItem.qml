import QtQuick
import Quickshell
import Quickshell.Widgets

// One dock tile: a pinned launcher, an unpinned running group, or a
// separator. Toplevels are live objects, so indicator bindings track the
// windows themselves, not the snapshot they came from.
Rectangle {
    id: root
    required property var palette
    required property var settings
    // Declare the Repeater role on this component so its bindings receive
    // the same app record as the delegate.
    required property var modelData
    // Windows on another output still count, but interactions prefer this
    // screen's windows so a monitor's dock acts on what it shows first.
    required property var targetScreen
    required property bool backgroundShown
    required property int tileSize
    required property DockTip tip

    readonly property bool separator: !!modelData && modelData.kind === "separator"
    readonly property string name: modelData ? (modelData.entry ? modelData.entry.name : modelData.id) : ""
    readonly property var localWindows: modelData
        ? modelData.windows.filter(w => targetScreen && w.screens.indexOf(targetScreen) >= 0) : []
    readonly property bool running: !!modelData && modelData.windows.length > 0
    readonly property bool active: !!modelData && modelData.windows.some(w => w.activated)
    readonly property bool minimized: !!modelData && modelData.windows.length
        && !modelData.windows.some(w => !w.minimized)
    implicitWidth: separator ? 6 : tileSize
    radius: 7
    color: backgroundShown && hovered && !separator ? Qt.alpha(palette.hoverTint, 0.09) : "transparent"
    readonly property bool hovered: mouse.containsMouse

    function tipText() {
        if (!running) return name;
        const windows = modelData.windows;
        return name + "\n" + windows.slice(0, 4).map(w => w.title || "(untitled)").join("\n")
            + (windows.length > 4 ? "\n…" : "");
    }

    function iconSource(icon) {
        var value = String(icon || "");
        if (value.startsWith("/")) return Qt.resolvedUrl(value).toString();
        if (value.startsWith("file://") || value.startsWith("image://")) return value;
        return Quickshell.iconPath(value || "application-x-executable", true)
            || Quickshell.iconPath("application-x-executable", true);
    }

    // Prefer windows on this screen, falling back to everything the
    // application has on any output.
    function pool() {
        return localWindows.length ? localWindows : modelData.windows;
    }

    function launch() {
        // Use the resolved desktop id when one exists: raw window appIds do
        // not always match the desktop file GIO should start.
        var id = modelData.entry ? modelData.entry.id : modelData.id;
        var helper = decodeURIComponent(Qt.resolvedUrl("../launcher/launch.py").toString().replace(/^file:\/\//, ""));
        Quickshell.execDetached(["python3", helper, "app", id]);
    }

    function activate() {
        var list = pool();
        if (!list.length) { launch(); return; }
        var focused = list.find(w => w.activated);
        if (focused) { focused.minimized = true; return; }
        var target = list.find(w => !w.minimized) || list[0];
        target.minimized = false;
        target.activate();
    }

    function cycle() {
        var list = pool();
        if (!list.length) return;
        if (list.length === 1) { activate(); return; }
        var focused = list.findIndex(w => w.activated);
        var target = list[(focused + 1) % list.length];
        target.minimized = false;
        target.activate();
    }

    function closeFocused() {
        var list = pool();
        if (!list.length) return;
        var target = list.find(w => w.activated) || list[0];
        target.close();
    }

    Rectangle {
        visible: root.separator && root.backgroundShown
        anchors.centerIn: parent
        width: 1
        height: Math.round(parent.height * 0.5)
        color: Qt.alpha(root.palette.text, 0.22)
    }

    IconImage {
        visible: !root.separator
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -2
        // Grow upwards so the bottom edge never covers the status marker.
        transformOrigin: Item.Bottom
        width: root.settings.iconSize
        height: root.settings.iconSize
        source: root.separator ? "" : root.iconSource(root.modelData?.entry?.icon || "")
        scale: mouse.pressed ? 0.96 : root.hovered ? 1 + Math.min(0.14, 8 / width, (root.tileSize - width) / width) : 1
        opacity: root.minimized && !root.hovered ? 0.56 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    Rectangle {
        visible: !root.separator && root.running
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
        width: root.active ? 14 : 6
        height: 5
        radius: 2.5
        color: root.active ? root.palette.accent : root.palette.muted
        border.color: Qt.alpha(root.palette.background, 0.9)
        opacity: root.minimized ? 0.65 : 1
        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: !root.separator
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.tip.begin(root)
        onExited: root.tip.end(root)
        onClicked: event => {
            root.tip.end(root);
            if (event.button === Qt.LeftButton) root.activate();
            else if (event.button === Qt.RightButton) root.cycle();
            else root.closeFocused();
        }
    }
}
