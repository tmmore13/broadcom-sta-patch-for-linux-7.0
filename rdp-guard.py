#!/usr/bin/python3
"""One remote trial, local rollback. No dependence on the RDP session or DNS."""
import fcntl
import ipaddress
import json
import os
from pathlib import Path
import subprocess as sp
import sys
import time

DIR = Path(__file__).resolve().parent
UNIT = "wl-z840-2-guard.service"
EXPECTED = "142F2158BAA468AFD5AF57B"
BOOT = Path("/proc/sys/kernel/random/boot_id")
STATE = DIR / "armed"


def output(*args):
    return sp.check_output(args, text=True, timeout=5, stderr=sp.DEVNULL).strip()


def network(require_rdp):
    try:
        if not output("nmcli", "-g", "GENERAL.STATE", "device", "show", "wls5").startswith("100 "):
            return False
        routes = json.loads(output("ip", "-j", "-4", "route", "show", "default"))
        route = min(routes, key=lambda r: r.get("metric", 0))
        if route.get("dev") != "wls5":
            return False
        gw = str(ipaddress.IPv4Address(route["gateway"]))
        output("ping", "-n", "-I", "wls5", "-c", "1", "-W", "2", gw)
        if require_rdp:
            output("systemctl", "is-active", "--quiet", "xrdp")
            if not output("ss", "-Htn", "state", "established", "sport = :3389"):
                return False
        return True
    except (OSError, ValueError, KeyError, sp.SubprocessError):
        return False


def decide(elapsed, offline, healthy, confirm):
    if elapsed >= 900 or offline >= 240:
        return "rollback"
    if confirm and healthy >= 30:
        return "keep"
    return "wait"


def retire(result):
    STATE.rename(DIR / result)
    os.sync()
    try:
        sp.run(["systemctl", "disable", UNIT], check=False, timeout=20)
    except sp.SubprocessError:
        print("Unit cleanup delayed; armed marker already removed.", flush=True)


def rollback():
    snap = (DIR / "snapshot").read_text().strip()
    print("Remote trial failed. Starting verified local recovery.", flush=True)
    # Preflight before changing anything. Never reboot on a failed preflight.
    restore = [str(DIR / "restore-driver.sh"), "--snapshot", snap]
    sp.run(restore + ["--dry-run"], check=True, timeout=180)
    (DIR / "restoring").touch(exist_ok=False)
    os.sync()
    try:
        sp.run(restore + ["--apply-z840-rollback"], check=True, timeout=900)
    except (OSError, sp.SubprocessError):
        print("Recovery failed. Automatic reboot blocked.", flush=True)
        return 1
    retire("rolled-back")
    print("Original images restored. Requesting one fallback reboot.", flush=True)
    sp.run(["systemctl", "--no-block", "reboot"], check=True)
    return 0


def main(action):
    if action == "check":
        if not network(True):
            sys.exit("STOP: need connected wls5, responding gateway and established xrdp session")
        print("PASS: wls5, default gateway and established RDP connection")
        return 0
    if os.geteuid() or DIR.stat().st_uid or DIR.stat().st_mode & 0o077:
        sys.exit("Use the installed root-private guard")
    if not STATE.exists():
        return 0
    if not (DIR / "ready").exists():
        sys.exit("Trial is not armed and ready")
    boot = BOOT.read_text().strip()
    if boot == (DIR / "install-boot").read_text().strip():
        sys.exit("Trial starts on the next boot")
    if (DIR / "restoring").exists():
        print("Recovery was already initiated. Check the journal.", flush=True)
        return 0
    if action == "confirm":
        if not network(True) or Path("/sys/module/wl/srcversion").read_text().strip() != EXPECTED:
            sys.exit("Trial driver or remote access not confirmed")
        (DIR / "confirm").write_text(boot)
        print("Confirmation requested. Wait for the guard to report acceptance.")
        for _ in range(65):
            if (DIR / "accepted").exists():
                print("Accepted. Automatic rollback disarmed.")
                return 0
            time.sleep(1)
        sys.exit("Confirmation not accepted. Check service status.")
    if action != "watch":
        sys.exit("Expected check, watch or confirm")
    with (DIR / "lock").open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        clock = lambda: time.clock_gettime(time.CLOCK_BOOTTIME)
        trial = DIR / "trial-boot"
        if trial.exists() and trial.read_text() != boot:
            return rollback()
        trial.write_text(boot)
        last_good = clock()
        good_since = None
        while STATE.exists():
            ok = network(False)
            now = clock()
            if ok:
                last_good = now
                if good_since is None:
                    good_since = now
            else:
                good_since = None
            request = DIR / "confirm"
            confirmed = (request.exists() and request.read_text() == boot
                         and network(True))
            decision = decide(now, now - last_good,
                              now - good_since if ok else 0, confirmed)
            if decision == "rollback":
                return rollback()
            if decision == "keep":
                retire("accepted")
                return 0
            time.sleep(5)
    return 0


if __name__ == "__main__":
    os.environ.update(PATH="/usr/sbin:/usr/bin:/sbin:/bin", LC_ALL="C")
    sys.exit(main(sys.argv[1]))
