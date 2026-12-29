import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SHELL = ROOT / "home/dot_config/quickshell/dofs"
STATUS = SHELL / "scripts/executable_tailscale-status.sh"
ACTION = SHELL / "scripts/executable_tailscale-action.sh"


class TailscaleScriptTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.bin = self.directory / "bin"
        self.bin.mkdir()
        self.calls = self.directory / "calls"
        self.fixture_path = self.directory / "status.json"
        for name in ("timeout", "jq", "awk", "grep", "cat"):
            path = shutil.which(name)
            self.assertIsNotNone(path, name)
            (self.bin / name).symlink_to(path)

    def mock(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\n" + body)
        path.chmod(0o755)
        return path

    def mock_tailscale(self, status_code=0):
        return self.mock(
            "tailscale",
            f"""if [ "$1" = "status" ] && [ "$2" = "--json" ]; then
    cat "$TAILSCALE_FIXTURE"
    exit {status_code}
fi
printf '%s\\n' "$*" >> "$TAILSCALE_CALLS"
if [ -n "${{TAILSCALE_FAIL:-}}" ]; then
    printf '%s\\n' "$TAILSCALE_FAIL" >&2
    exit 1
fi
exit 0
""",
        )

    def env(self, **extra):
        return dict(
            os.environ,
            PATH=str(self.bin),
            TAILSCALE_FIXTURE=str(self.fixture_path),
            TAILSCALE_CALLS=str(self.calls),
            **extra,
        )

    def run_script(self, script, *args, **env):
        return subprocess.run(
            ["/bin/bash", str(script), *args],
            env=self.env(**env),
            capture_output=True,
            text=True,
            timeout=5,
        )

    def fixture(self, **overrides):
        data = {
            "BackendState": "Running",
            "AuthURL": "",
            "TUN": True,
            "Version": "1.106.6",
            "CurrentTailnet": {
                "Name": "user@example.com",
                "MagicDNSSuffix": "tail1234.ts.net",
                "MagicDNSEnabled": True,
            },
            "Self": {
                "HostName": "fedora",
                "DNSName": "fedora.tail1234.ts.net.",
                "TailscaleIPs": ["100.64.0.1", "2001:db8::1"],
            },
            "Peer": {
                "one": {
                    "HostName": "tablet",
                    "Online": False,
                    "ExitNode": False,
                    "ExitNodeOption": False,
                },
                "two": {
                    "HostName": "phone",
                    "Online": True,
                    "ExitNode": False,
                    "ExitNodeOption": False,
                },
                "three": {
                    "HostName": "gateway",
                    "Online": True,
                    "ExitNode": True,
                    "ExitNodeOption": True,
                },
            },
            "Health": ["Tailscale is low on entropy"],
        }
        data.update(overrides)
        return data

    def write_fixture(self, data):
        self.fixture_path.write_text(json.dumps(data))

    def test_running_status_summarizes_tailnet_and_peers(self):
        self.mock_tailscale()
        self.write_fixture(self.fixture())
        result = self.run_script(STATUS)
        self.assertEqual(result.returncode, 0, result.stderr)
        status = json.loads(result.stdout)
        self.assertTrue(status["available"])
        self.assertEqual(status["state"], "running")
        self.assertEqual(status["hostname"], "fedora")
        self.assertEqual(status["dnsName"], "fedora.tail1234.ts.net")
        self.assertEqual(status["ipv4"], "100.64.0.1")
        self.assertEqual(status["ipv6"], "2001:db8::1")
        self.assertEqual(status["peersOnline"], 2)
        self.assertEqual(status["peersTotal"], 3)
        self.assertEqual(status["onlinePeers"], ["gateway", "phone"])
        self.assertEqual(status["exitNode"], "gateway")
        self.assertEqual(status["exitNodeOptions"], ["gateway"])
        self.assertEqual(status["health"], ["Tailscale is low on entropy"])
        self.assertTrue(status["tun"])

    def test_stopped_status_parses_json_even_when_cli_exits_nonzero(self):
        self.mock_tailscale(status_code=1)
        self.write_fixture(self.fixture(BackendState="Stopped", Peer={}, Health=[]))
        result = self.run_script(STATUS)
        self.assertEqual(result.returncode, 0, result.stderr)
        status = json.loads(result.stdout)
        self.assertTrue(status["available"])
        self.assertEqual(status["state"], "stopped")
        self.assertEqual(status["peersTotal"], 0)
        self.assertEqual(status["onlinePeers"], [])

    def test_missing_cli_and_invalid_status_are_reported_without_failing(self):
        self.write_fixture(self.fixture())
        result = self.run_script(STATUS)
        self.assertEqual(result.returncode, 0, result.stderr)
        missing = json.loads(result.stdout)
        self.assertFalse(missing["available"])
        self.assertEqual(missing["state"], "unavailable")
        self.assertIn("not installed", missing["error"])

        self.mock_tailscale()
        self.fixture_path.write_text("not json")
        result = self.run_script(STATUS)
        self.assertEqual(result.returncode, 0, result.stderr)
        invalid = json.loads(result.stdout)
        self.assertTrue(invalid["available"])
        self.assertEqual(invalid["state"], "unavailable")
        self.assertIn("unavailable", invalid["error"].lower())

    def test_toggle_down_and_up(self):
        self.mock_tailscale()
        self.write_fixture(self.fixture())
        down = self.run_script(ACTION, "toggle", "running")
        self.assertEqual(down.returncode, 0, down.stderr)
        self.assertEqual(down.stdout.strip(), "Tailscale disconnected")
        self.assertEqual(self.calls.read_text().splitlines(), ["down"])

        self.calls.write_text("")
        up = self.run_script(ACTION, "toggle", "stopped")
        self.assertEqual(up.returncode, 0, up.stderr)
        self.assertEqual(up.stdout.strip(), "Tailscale connected")
        self.assertEqual(self.calls.read_text().splitlines(), ["up --timeout=10s"])

    def test_login_state_opens_auth_url_without_starting_tailscale(self):
        self.mock_tailscale()
        self.write_fixture(
            self.fixture(BackendState="NeedsLogin", AuthURL="https://login.tailscale.com/a/abc")
        )
        opened = self.directory / "opened"
        self.mock("xdg-open", 'printf "%s\\n" "$1" >> "$TAILSCALE_OPENED"\n')
        result = self.run_script(
            ACTION, "toggle", "needslogin", TAILSCALE_OPENED=str(opened)
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "Opened Tailscale login")
        self.assertNotIn("login.tailscale.com", self.run_script(STATUS).stdout)
        self.assertEqual(
            opened.read_text().splitlines(), ["https://login.tailscale.com/a/abc"]
        )
        self.assertFalse(self.calls.exists())

    def test_login_link_generated_by_up_stays_out_of_notifications(self):
        self.mock_tailscale()
        self.write_fixture({"BackendState": "NeedsLogin"})
        link = "https://login.tailscale.com/a/example"
        self.mock("xdg-open", 'printf "%s" "$1" > "$TAILSCALE_OPENED"')
        opened = self.directory / "opened"
        result = self.run_script(
            ACTION, "toggle", "needslogin", TAILSCALE_OPENED=str(opened),
            TAILSCALE_FAIL="To authenticate, visit:\n\t" + link + "\ntimed out",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(opened.read_text(), link)
        self.assertNotIn(link, result.stdout + result.stderr)

    def test_copy_uses_wl_copy_stdin(self):
        copied = self.directory / "copied"
        self.mock("wl-copy", f'cat > "{copied}"\n')
        result = self.run_script(ACTION, "copy", "100.64.0.1")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "Copied Tailscale IP")
        self.assertEqual(copied.read_text(), "100.64.0.1")

    def test_permission_failure_falls_back_to_pkexec(self):
        self.mock_tailscale()
        self.write_fixture(self.fixture())
        pkexec_calls = self.directory / "pkexec-calls"
        self.mock(
            "pkexec",
            'printf "%s\\n" "$*" >> "$TAILSCALE_PKEXEC_CALLS"\nexit 0\n',
        )
        result = self.run_script(
            ACTION,
            "toggle",
            "running",
            TAILSCALE_FAIL="access denied: cannot operate on tailscaled without being root or operator",
            TAILSCALE_PKEXEC_CALLS=str(pkexec_calls),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "Tailscale disconnected")
        self.assertEqual(pkexec_calls.read_text().splitlines(), ["tailscale down"])

    def test_action_error_is_reported_on_stderr(self):
        self.mock_tailscale()
        self.write_fixture(self.fixture())
        self.mock("pkexec", 'printf "%s\\n" "Request dismissed" >&2\nexit 126\n')
        result = self.run_script(
            ACTION,
            "down",
            TAILSCALE_FAIL="permission denied",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stderr.strip(), "Request dismissed")
        self.assertEqual(result.stdout, "")


class TailscaleWiringTests(unittest.TestCase):
    def test_bar_module_service_and_ipc_are_wired(self):
        config = json.loads((SHELL / "bar/config.json").read_text())
        settings = (SHELL / "bar/Settings.qml").read_text()
        self.assertIn("tailscale", config["modules"])
        self.assertIn('"tailscale"', settings.split("knownModules:", 1)[1].split("\n", 1)[0])
        status = (SHELL / "bar/StatusModule.qml").read_text()
        self.assertIn('case "tailscale": return tailscale;', status)
        self.assertIn("root.service.tailscale.toggle()", status)
        self.assertIn("iconComponent: Component", status)
        logo = (SHELL / "bar/TailscaleLogo.qml").read_text()
        self.assertIn("connectedPattern: [0, 0, 0, 1, 1, 1, 0, 1, 0]", logo)
        service = (SHELL / "services/BarService.qml").read_text()
        self.assertIn('TailscaleService { id: tailscale; enabled: !root.testing && root.has("tailscale") }', service)
        shell = (SHELL / "shell.qml").read_text()
        self.assertIn('target: "tailscale"', shell)
        wrapper = (
            ROOT / "home/dot_config/niri/scripts/executable_quickshell-launcher.sh"
        ).read_text()
        self.assertIn("ipc call tailscale ping", wrapper)


if __name__ == "__main__":
    unittest.main()
