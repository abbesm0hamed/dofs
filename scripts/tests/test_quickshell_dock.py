"""Exercise the dock's real layer surface with isolated settings and state."""
import json
from itertools import groupby
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest


SHELL = Path(__file__).resolve().parents[2] / "home/dot_config/quickshell/dofs"


@unittest.skipUnless(os.environ.get("DOFS_QML_TEST") == "1" and os.environ.get("WAYLAND_DISPLAY"),
                     "requires Quickshell and a Wayland session with ext-background-effect")
class DockTests(unittest.TestCase):
    def test_background_toggles_keep_the_same_surface(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary)
            shutil.copytree(SHELL / "dock", path / "dock")
            (path / "bar").symlink_to(SHELL / "bar")
            config = path / "dock/config.json"
            config.write_text(json.dumps(dict(json.loads(config.read_text()),
                                              launchers=[], showRunning=False)))
            state = path / "state/dofs/dock.json"
            state.parent.mkdir(parents=True)
            state.write_text('{"shown":true}')
            (path / "shell.qml").write_text('''import QtQuick
import Quickshell
import "bar"
import "dock"

ShellRoot {
    BarPalette { id: colors }
    DockHost { id: dock; palette: colors }
    Timer {
        running: dock.stateLoaded
        interval: 250
        repeat: true
        property int step: 0
        onTriggered: {
            if (step === 0 && !dock.backgroundShown) console.error("legacy state did not default to glass");
            if (++step <= 3) dock.toggleBackground();
            else Qt.quit();
        }
    }
}
''')
            result = subprocess.run(
                ["qs", "-p", temporary, "--no-color"], text=True, capture_output=True, timeout=8,
                env=dict(os.environ, XDG_STATE_HOME=str(path / "state"), QT_QPA_PLATFORM="wayland",
                         DOFS_DOCK_TEST="0", WAYLAND_DEBUG="client"),
            )
            lines = [line for line in (result.stdout + result.stderr).splitlines()
                     if re.search(r"ERROR|WARN scene:|get_layer_surface\(|set_blur_region\(", line)]
            trace = "\n".join(lines)
            self.assertEqual(result.returncode, 0, trace)
            self.assertNotRegex(trace, r"ERROR|WARN scene:")
            surfaces = [line for line in lines if "get_layer_surface(" in line]
            self.assertTrue(surfaces, trace)
            self.assertTrue(all('"dofs-dock"' in line for line in surfaces), trace)
            # Each output must update its original effect object through all three
            # toggles. Resizing during startup may repeat a region submission.
            regions = re.findall(r"ext_background_effect_surface_v1[#@](\d+)\.set_blur_region\(([^)]*)\)", trace)
            self.assertEqual(len({key for key, _ in regions}), len(surfaces), trace)
            for key in {key for key, _ in regions}:
                values = ("wl_region" in value for surface, value in regions if surface == key)
                self.assertEqual([v for v, _ in groupby(values)][-4:], [True, False, True, False], trace)
            self.assertEqual(json.loads(state.read_text()), {"shown": True, "backgroundShown": False})


if __name__ == "__main__":
    unittest.main()
