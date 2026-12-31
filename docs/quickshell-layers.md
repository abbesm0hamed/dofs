# Quickshell layers

`home/dot_config/quickshell/dofs/shell.qml` is the composition root. It constructs
session providers once and passes references to the features that need them.
For example, monitoring, brightness and `bar status` all use `stats`. The
visualizer receives `sound.sheet` so it can open the existing mixer.

The model borrows explicit dependencies, shared providers and scoped resources
from Effect. QML supplies the implementation: `required` properties declare
inputs, object ids connect them, `Component` creates per-output views, and
`Loader.active` controls acquisition and release. The wiring is static. Only
trusted QML in the shell can add code. JSON configuration selects widgets.

## Add a feature

Create `bar/ExampleLayer.qml`:

```qml
import QtQuick
import "../components"

WidgetLayer {
    id: root
    key: "example"
    required property SheetController controller
    actions: [{name: "Example", icon: "preferences-system", keywords: "sample"}]
    toggleFromShortcut: true

    widget: WidgetButton {
        bar: root.bar
        text: "Example"
        onClicked: root.sheet.toggle()
    }
    sheet: SheetHost {
        id: example
        controller: root.controller
        SheetWindow {
            host: example
            layerName: "dofs-example"
            preferredHeight: 100
            PanelHeader {
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
                title: "Example"
                palette: example.palette
                onCloseRequested: example.close()
            }
        }
    }
}
```

Add `ExampleLayer { bar: ui; controller: sheets }` inside `LayerSet` in
`shell.qml`. Add `"example"` to `bar/config.json` to display the button.
The sheet works through launcher search and IPC even when the button is hidden.
No change to the wrapper, existing features or launcher JSON is needed.

```sh
qs -c dofs ipc call layers status
qs -c dofs ipc call layers activate example
qs -c dofs ipc call launcher openEntry example
```

`activate` uses the layer's shortcut policy. `openEntry` and selecting a
launcher result always open the sheet. For tabbed sheets, declare aliases
in `sections` and use each alias as an action `id`; see `ConnectivityLayer`.
Keys and aliases share one namespace. Native routes take precedence over external
launcher actions. Invalid or duplicate registrations produce a diagnostic in
`layers status` and prevent `layers ping` from returning `ready`.

Use `Layer` for a sheet without a widget. A feature may also own a dedicated
`IpcHandler` for specialized operations, e.g. `TailscaleLayer`. Use `SheetIpc`
for the simple open/close/toggle API. Keep target names unique; custom IPC
targets are registered by Quickshell separately from the layer catalog.

## Choose a lifetime

| Lifetime | Owner | Example |
| --- | --- | --- |
| Session | Composition root or persistent host | Niri events, idle policy, notification history, wallpaper surfaces |
| Enabled widget | One layer, shared across screens | `ClockLayer` loads a timer; `UpdatesLayer` gates its command source |
| Open sheet | `SheetHost.opened` or `onPreparing` | Audio bridge, theme scan |
| Output | `widget` component | Expanded monitoring drawer, tray popup anchor |

Avoid starting a poller inside a widget delegate. Bind optional providers to
`enabled`; changing the configured module list will update them. A hidden bar
retains the user's configured modules. Keep session-critical policies independent
of their buttons.

## Test a layer

Instantiate a layer in a small `ShellRoot` and supply a fixture in place of the
live provider. `scripts/tests/test_quickshell_layers.py` injects a fake compositor,
constructs two views, drops one, disables the provider and checks that the sheet
still works. It also checks duplicate keys and aliases.

```sh
DOFS_QML_TEST=1 python3 -B scripts/tests/test_quickshell_layers.py
DOFS_QML_TEST=1 python3 -B scripts/tests/test_quickshell_bar.py
```

The first test runs offscreen. The second includes a hidden shell on Wayland and
checks the composed catalog, IPC, configuration reloads and Niri reconnection.
