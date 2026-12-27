"""Run with python3 tests/smoke.py IMAGE. Set CONTAINER_ENGINE=podman for Podman."""

import base64
import hashlib
import json
import os
import platform
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ENGINE = os.environ.get("CONTAINER_ENGINE", "docker")
TESTS = Path(__file__).resolve().parent
OPTIONS = {
    "device": "/dev/serial/by-id/test-coupler",
    "user": "test&user",
    "password": "dummy-only<&>",
    "licensee": "Smith & Sons <Lab>",
    "license_keys": ["test&one", "*"],
}


class SmokeTest(unittest.TestCase):
    def run_service(self, *, real=False, **overrides):
        with tempfile.TemporaryDirectory() as folder:
            options = Path(folder) / "options.json"
            config = OPTIONS | overrides
            options.write_text(json.dumps(config))
            # Emulate a stable Supervisor device path using the container's own tty.
            devices = Path(folder) / "devices"
            devices.mkdir()
            (devices / "test-coupler").symlink_to("/dev/tty")
            name = f"lcnpchk-{options.parent.name}"
            mount = (
                f"{TESTS}/check-listeners:/etc/services.d/check-listeners/run:ro"
                if real
                else f"{TESTS}/pchk-stub:/lcnpchk/lcnpchk:ro"
            )
            cmd = [
                ENGINE,
                "run",
                "--rm",
                "--name",
                name,
                "--pull=never",
                "--network=none",
                "--cap-drop=ALL",
                "--security-opt=no-new-privileges",
                "--tmpfs",
                "/data",
                "-v",
                f"{options}:/data/options.json:ro",
                "-v",
                f"{devices}:/dev/serial/by-id:ro",
                "-v",
                mount,
                IMAGE,
            ]
            try:
                result = subprocess.run(
                    cmd, check=False, capture_output=True, text=True, timeout=30
                )
            except subprocess.TimeoutExpired as exc:
                subprocess.run([ENGINE, "rm", "-f", name], check=False)
                self.fail(f"Container timed out after 30 seconds: {exc.stderr!r}")
            self.assertNotIn(OPTIONS["password"], result.stdout + result.stderr)
            return result

    @unittest.skipUnless(platform.machine() == "x86_64", "Pi startup requires real hardware")
    def test_vendor_listeners(self):
        result = self.run_service(
            real=True,
            device="/dev/ttyUSB0",
            user="test",
            password="dummy-password",
            licensee="Test",
            license_keys=["dummy"],
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("PCHK and RPC listening", result.stdout, result.stderr)

    def test_config_and_service_restart(self):
        for overrides in (
            {},
            {
                "device": "ttyUSB0",
                "num_host_connections": 3,
                "timeout": 600,
                "host_id": 19,
                "sync_time": "pool.ntp.org",
            },
        ):
            with self.subTest(options=overrides):
                result = self.run_service(**overrides)
                self.assertEqual(result.returncode, 42, result.stderr)
                snapshots = [
                    base64.b64decode(line.removeprefix("PCHK_XML="))
                    for line in result.stdout.splitlines()
                    if line.startswith("PCHK_XML=")
                ]
                self.assertEqual(len(snapshots), 2)
                self.assertEqual(snapshots[0], snapshots[1])
                root = ET.fromstring(snapshots[0])
                self.assertEqual(root.findtext(".//Licensee"), OPTIONS["licensee"])
                self.assertEqual(
                    [k.text for k in root.findall(".//LicenseKey")], OPTIONS["license_keys"]
                )
                digest = hashlib.md5(OPTIONS["password"].encode(), usedforsecurity=False)
                self.assertEqual(
                    root.findtext("Communication/User"), f"{OPTIONS['user']}:{digest.hexdigest()}"
                )
                self.assertEqual(
                    root.findtext("Communication/LCNPort"), overrides.get("device", "tty")
                )
                self.assertEqual(
                    root.findtext("Communication/HostId"), str(overrides.get("host_id", 4))
                )
                self.assertEqual(
                    root.findtext("Communication/TCPInactivityTimeout"),
                    str(overrides.get("timeout", 1800)),
                )
                self.assertEqual(
                    root.findtext("LcnRealTimeClockSync"), overrides.get("sync_time", "")
                )
                self.assertEqual(
                    [n.text for n in root.findall(".//numHostConnections")],
                    [str(overrides.get("num_host_connections", 1))],
                )

    def test_invalid_options_stop_before_service_start(self):
        for overrides in (
            {"num_host_connections": 0},
            {"password": ""},
            {"user": "lcn", "password": "lcn"},
            {"license_keys": []},
        ):
            with self.subTest(options=overrides):
                result = self.run_service(**overrides)
                self.assertNotIn(result.returncode, (0, 42, 125, 126, 127), result.stderr)
                self.assertNotIn("PCHK_XML=", result.stdout)


if __name__ == "__main__":
    IMAGE = sys.argv.pop(1)
    unittest.main()
