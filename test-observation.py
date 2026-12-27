"""Offline tests of the comparison CLI using synthetic journal events."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


class Observation(unittest.TestCase):
    def run_case(self, events, window=120, kernel=True):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "build").mkdir()
            (root / "build/trial-boots.json").write_text('["previous","ended"]')
            script = root / "compare-boots.py"
            script.write_text(Path(__file__).with_name(script.name).read_text())
            lines = []
            if kernel:
                lines.append(dict(__MONOTONIC_TIMESTAMP=0, _TRANSPORT="kernel",
                                  MESSAGE="Linux version test"))
            for timestamp, event in events:
                lines.append(dict(__MONOTONIC_TIMESTAMP=round(timestamp * 1000000),
                                  _SYSTEMD_UNIT="wpa_supplicant.service",
                                  MESSAGE="wls5: " + (event if event.startswith("Association ") else "CTRL-EVENT-" + event) + " "))
            (root / "journalctl").write_text("#!/bin/sh\ncat <<'END'\n" +
                                             "\n".join(map(json.dumps, lines)) + "\nEND\n")
            (root / "journalctl").chmod(0o700)
            return subprocess.run([sys.executable, str(script), "--seconds", str(window)],
                                  text=True, capture_output=True, env={"PATH": f"{root}:/usr/bin"})

    def test_retries_and_cutoff(self):
        result = self.run_case([(10, "CONNECTED"), (30, "DISCONNECTED locally_generated=1"),
                                (45, "DISCONNECTED"), (70, "CONNECTED"),
                                (100, "DISCONNECTED"), (121, "CONNECTED")])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("disconnected=3 local=1", result.stdout)
        self.assertIn("completed disconnect gaps=1, mean=40.00s", result.stdout)
        self.assertIn("unmatched disconnect at cutoff: at least 20.00s", result.stdout)

    def test_stable_short_boot(self):
        result = self.run_case([(5, "CONNECTED"), (60, "SCAN-FAILED")])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Coverage: 60/120", result.stdout)
        self.assertIn("reconnection time unavailable", result.stdout)
        self.assertIn("activation rate unavailable", result.stdout)

    def test_missing_start(self):
        result = self.run_case([(50, "CONNECTED")], kernel=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Missing journal boot start", result.stderr)

    def test_silent_stall_without_disconnect(self):
        failure = "Association request to the driver failed"
        result = self.run_case([(5, "CONNECTED"), (30, failure), (60.5, failure)])
        self.assertIn("request_failed=2", result.stdout)
        self.assertIn("no recorded recovery after activation loss/request failure for 30.50s", result.stdout)
        recovered = self.run_case([(5, "CONNECTED"), (30, failure), (60, "CONNECTED")])
        self.assertNotIn("no recorded recovery", recovered.stdout)

    def test_all_rejections(self):
        result = self.run_case([(1, "ASSOC-REJECT status_code=1"),
                                (2, "ASSOC-REJECT status_code=16"),
                                (3, "ASSOC-REJECT status_code=160"),
                                (4, "ASSOC-REJECT"), (5, "CONNECTED"),
                                (130, "ASSOC-REJECT status_code=16")])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("status16=1 ", result.stdout)
        self.assertIn("association rejections=4, by status={'1': 1, '16': 1, '160': 1, 'unknown': 1}", result.stdout)

    def test_five_hour_limit(self):
        result = self.run_case([(5, "CONNECTED"), (18001, "DISCONNECTED"),
                                (86400, "CONNECTED")], 86400)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("current boot first 18000s connected=1 disconnected=0", result.stdout)
        self.assertIn("current boot (extended) first 86400s connected=2 disconnected=1", result.stdout)


if __name__ == "__main__":
    unittest.main(verbosity=2)
