import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class QuickshellRefreshTests(unittest.TestCase):
    def run_target(self, target, apply_status=0):
        with tempfile.TemporaryDirectory() as directory:
            directory = Path(directory)
            log = directory / "calls.jsonl"
            for command in ("chezmoi", "bash"):
                executable = directory / command
                executable.write_text(
                    "#!/usr/bin/env python3\n"
                    "import json, os, sys\n"
                    "from pathlib import Path\n"
                    "name = Path(sys.argv[0]).name\n"
                    "with open(os.environ['CALL_LOG'], 'a') as log:\n"
                    "    log.write(json.dumps([name, *sys.argv[1:]]) + '\\n')\n"
                    "sys.exit(int(os.environ['APPLY_STATUS']) if name == 'chezmoi' else 0)\n"
                )
                executable.chmod(0o755)
            result = subprocess.run(
                ["make", "-j4", target],
                cwd=ROOT,
                env=dict(
                    os.environ,
                    PATH=f"{directory}:{os.environ['PATH']}",
                    HOME=str(directory),
                    CALL_LOG=str(log),
                    APPLY_STATUS=str(apply_status),
                ),
                capture_output=True,
                text=True,
                timeout=10,
            )
            calls = [json.loads(line) for line in log.read_text().splitlines()]
            return result, calls, directory

    def test_refresh_applies_only_ui_before_restart(self):
        result, calls, home = self.run_target("qs-refresh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls, [
            ["chezmoi", "apply", "--recursive", "--source", str(ROOT / "home"),
             str(home / ".config/quickshell/dofs"),
             str(home / ".config/niri/scripts/quickshell-launcher.sh")],
            ["bash", str(ROOT / "home/dot_config/niri/scripts/executable_quickshell-launcher.sh"),
             "--restart"],
        ])

    def test_failed_apply_does_not_restart(self):
        result, calls, _ = self.run_target("qs-refresh", apply_status=1)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual([call[0] for call in calls], ["chezmoi"])

    def test_restart_does_not_apply(self):
        result, calls, _ = self.run_target("qs-restart")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([call[0] for call in calls], ["bash"])
        self.assertEqual(calls[0][-1], "--restart")


if __name__ == "__main__":
    unittest.main()
