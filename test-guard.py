"""Exercise the guard with an artificial clock and mocked system operations."""
import importlib.util
from pathlib import Path
import tempfile
from unittest.mock import Mock
from types import SimpleNamespace
import subprocess

spec = importlib.util.spec_from_file_location("guard", Path(__file__).with_name("rdp-guard.py"))
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)


def test(label, link, confirm=False, failed=False, second=False, original=False):
    with tempfile.TemporaryDirectory() as td:
        guard.DIR = d = Path(td)
        guard.STATE = d / "armed"
        guard.BOOT = d / "boot"
        guard.BOOT.write_text("old" if original else "trial")
        (d / "install-boot").write_text("old")
        (d / "snapshot").write_text("/mock/full")
        (d / "ready").touch()
        guard.STATE.touch()
        if confirm:
            (d / "confirm").write_text("trial")
        if second:
            (d / "trial-boot").write_text("earlier")
        now = [0]
        guard.time = SimpleNamespace(CLOCK_BOOTTIME=1, clock_gettime=lambda _: now[0],
                                     sleep=lambda n: now.__setitem__(0, now[0]+n))
        guard.network = lambda require_rdp: link(now[0])
        guard.os = SimpleNamespace(geteuid=lambda: 0, sync=lambda: None)
        guard.sp = SimpleNamespace(run=Mock(), SubprocessError=subprocess.SubprocessError)
        if failed:
            guard.sp.run.side_effect = [None, subprocess.CalledProcessError(1, "mock")]
        # Simulate root ownership of just the disposable test directory.
        from unittest.mock import patch
        stat = Path.stat
        with patch.object(Path, "stat", lambda p: SimpleNamespace(st_uid=0, st_mode=0o700)
                          if p == d else stat(p)):
            try:
                guard.main("watch")
            except SystemExit:
                assert original
        commands = [c.args[0][-1] for c in guard.sp.run.call_args_list]
        if original:
            assert not commands
        elif failed:
            assert commands == ["--dry-run", "--apply-z840-rollback"]
        elif confirm and not second:
            assert (d / "accepted").exists() and "reboot" not in commands and now[0] >= 30
        else:
            assert commands == ["--dry-run", "--apply-z840-rollback", guard.UNIT, "reboot"]
            assert (d / "rolled-back").exists() and not guard.STATE.exists()
        print("PASS", label, now[0], "seconds")


test("no Wi-Fi", lambda _: False)
test("gateway but no RDP confirmation", lambda _: True)
test("RDP confirmation", lambda _: True, confirm=True)
test("brief outage and recovery", lambda t: t >= 90, confirm=True)
test("rollback failure blocks reboot", lambda _: False, failed=True)
test("second trial boot", lambda _: True, second=True)
test("installation boot never activates guard", lambda _: True, original=True)
