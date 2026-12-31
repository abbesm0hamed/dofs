"""Compose a test-only feature without the desktop, action scripts or a compositor."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SHELL = Path(__file__).resolve().parents[2] / "home/dot_config/quickshell/dofs"


@unittest.skipUnless(os.environ.get("DOFS_QML_TEST") == "1", "requires qs")
class LayerTests(unittest.TestCase):
    def test_composition_and_lifetimes(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary)
            for name in ("layers", "components", "bar", "services"):
                (path / name).symlink_to(SHELL / name)
            (path / "shell.qml").write_text("""import QtQuick
import Quickshell
import "layers"
import "components"
import "bar"

ShellRoot {
    QtObject {
        id: fake
        property bool pending: false
        signal focusedOutput(string name)
        function requestFocusedOutput() { focusedOutput("test"); }
    }
    SheetController {
        id: sheets
        niri: fake
        palette: ({})
        barHeight: 24
        screens: [{name: "test"}]
    }
    BarPalette { id: colors }
    BarContext {
        id: ui
        palette: colors
        property var modules: ["sample", "clock"]
        settings: ({modules, height: 24, font: "Inter", fontSize: 13, iconSize: 11})
        testing: false
    }
    component Sample: WidgetLayer {
        id: owner
        key: "sample"
        required property SheetController controller
        required property var counter
        actions: [{name: "Sample"}, {id: "details", name: "Details"}]
        sections: ({details: "advanced"})
        toggleFromShortcut: true
        sheet: SheetHost {
            controller: owner.controller
            property string tab: ""
            onPreparing: section => tab = section || "default"
        }
        Loader {
            id: shared
            active: owner.enabled
            sourceComponent: QtObject {
                Component.onCompleted: owner.counter.starts++
                Component.onDestruction: owner.counter.stops++
            }
        }
        widget: Item { readonly property var provider: shared.item }
    }
    QtObject { id: counts; property int starts: 0; property int stops: 0 }
    LayerSet {
        id: features
        Sample { id: sample; bar: ui; controller: sheets; counter: counts }
        ClockLayer { bar: ui }
    }
    LayerSet {
        id: duplicate
        Layer { key: "same" }
        Layer { key: "same" }
    }
    LayerSet {
        id: conflict
        Layer { key: "radio"; sections: ({wifi: "wifi"}); sheet: SheetHost { controller: sheets } }
        Layer { key: "wifi" }
    }
    Loader { id: first; sourceComponent: features.widgets.sample }
    Loader { id: second; sourceComponent: features.widgets.sample }
    Loader { id: clock; sourceComponent: features.widgets.clock }
    Timer {
        interval: 30
        running: true
        repeat: true
        property int phase: 0
        onTriggered: {
            try {
                if (!phase) {
                    if (features.error || features.actions.length !== 2) throw Error(features.error || "actions");
                    if (!duplicate.error.includes("same") || !conflict.error.includes("wifi")) throw Error("duplicates");
                    if (features.dispatch("toString", false)) throw Error("inherited route");
                    if (!clock.item.text) throw Error("clock inactive");
                    if (counts.starts !== 1 || !first.item.provider || first.item.provider !== second.item.provider)
                        throw Error("provider not shared");
                    if (first.item === second.item) throw Error("widget shared");
                    features.dispatch("details", false);
                    if (!sample.sheet.opened || sample.sheet.tab !== "advanced") throw Error("section dispatch");
                    features.shortcut("sample");
                    if (sample.sheet.opened) throw Error("shortcut did not toggle");
                    first.active = false;
                    if (!second.item.provider || counts.stops) throw Error("output removed shared provider");
                    ui.modules = [];
                    phase++;
                    return;
                }
                if (counts.stops !== 1 || second.item.provider || clock.item.text) throw Error("provider not released");
                features.dispatch("sample", false);
                if (!sample.sheet.opened) throw Error("disabled widget took sheet down");
                console.warn("LAYERS_PASS");
            } catch (error) { console.error(error); }
            Qt.quit();
        }
    }
}
""")
            result = subprocess.run(
                ["qs", "-p", temporary, "--no-color"], timeout=8,
                env=dict(os.environ, QT_QPA_PLATFORM="offscreen"),
                text=True, capture_output=True,
            )
            self.assertIn("LAYERS_PASS", result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
