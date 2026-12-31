import QtQuick
import Quickshell

// Shared UI inputs. OS services are supplied separately to their consumers.
QtObject {
    required property var settings
    required property var palette
    property bool initialized: true
    property bool testing: Quickshell.env("DOFS_BAR_TEST") === "1"
    function enabled(key) { return initialized && !testing && settings.modules.includes(key); }
}
