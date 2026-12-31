import QtQuick
import Quickshell

// Only the active host owns keyboard focus. Its services can outlive the surface.
Scope {
    id: root
    required property var niri
    required property var palette
    required property int barHeight
    property var active: null
    property var targetScreen: null
    property var screens: Quickshell.screens
    property bool queryAgain: false

    function show(host) {
        targetScreen = null;
        active = host;
        // A query already in flight belongs to an earlier opening.
        queryAgain = niri.pending;
        if (!queryAgain) niri.requestFocusedOutput();
    }

    function dismiss(host) {
        if (active !== host) return;
        active = null;
        targetScreen = null;
    }

    Connections {
        target: root.niri
        function onFocusedOutput(name) {
            if (!root.active) return;
            if (root.queryAgain) {
                root.queryAgain = false;
                root.niri.requestFocusedOutput();
                return;
            }
            root.targetScreen = root.screens.find(s => s.name === name) || root.screens[0] || null;
            if (!root.targetScreen) root.dismiss(root.active);
        }
    }
    onScreensChanged: {
        if (targetScreen && screens.indexOf(targetScreen) < 0) dismiss(active);
    }
}
