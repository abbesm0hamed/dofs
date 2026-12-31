import QtQuick
import Quickshell
import "../components"

// A shell-scoped provider. Only the widget factory is instantiated per output.
Scope {
    required property string key
    property Component widget
    property SheetHost sheet
    property var sections: ({})
    property var actions: []
    property bool toggleFromShortcut: false
}
