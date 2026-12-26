"""Read-only journal comparison. Print counters and timing, never journal text."""
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument("--seconds", type=int, default=120)
args = parser.parse_args()
if args.seconds < 1 or args.seconds > 86400:
    parser.error("select a window of 1 to 86400 seconds")
if Path("/sys/module/wl/srcversion").read_text().strip() != "84AE1E32380296728D0351A":
    raise SystemExit("Unexpected live source ID; check the boot history before comparing.")


def read_boot(boot):
    cmd = ["journalctl", "-b", str(boot), "--no-pager", "-o", "json",
           "--output-fields=MESSAGE,_TRANSPORT,_SYSTEMD_UNIT"]
    events = []
    with subprocess.Popen(cmd, stdout=subprocess.PIPE) as proc:
        for raw in proc.stdout:
            record = json.loads(raw)
            elapsed = int(record["__MONOTONIC_TIMESTAMP"]) / 1_000_000
            message = record.get("MESSAGE")
            if not isinstance(message, str):
                continue
            unit = record.get("_SYSTEMD_UNIT")
            if record.get("_TRANSPORT") == "kernel":
                if message.startswith("Linux version "):
                    events.append((elapsed, "kernel"))
                if "Unpatched return thunk in use" in message:
                    events.append((elapsed, "thunk"))
                if "WARNING: net/wireless/sme.c:" in message:
                    events.append((elapsed, "sme"))
            elif unit == "wpa_supplicant.service" and "wls5: " in message:
                for pattern, name in [("CTRL-EVENT-CONNECTED ", "connected"),
                                      ("CTRL-EVENT-DISCONNECTED ", "disconnected"),
                                      ("status_code=16", "status16"),
                                      ("CTRL-EVENT-SCAN-FAILED", "scan_failed")]:
                    if pattern in message:
                        events.append((elapsed, name))
                if "CTRL-EVENT-DISCONNECTED " in message and "locally_generated=1" in message:
                    events.append((elapsed, "local"))
                if "Authentication " in message and "timed out" in message:
                    events.append((elapsed, "auth_timeout"))
            elif unit == "NetworkManager.service" and "device (wls5): " in message:
                if "Activation: successful" in message:
                    events.append((elapsed, "activated"))
                if "Activation: failed" in message:
                    events.append((elapsed, "failed"))
    if proc.returncode or not any(name == "kernel" for _, name in events):
        raise SystemExit("Missing journal boot start; cannot establish an observation window.")
    return events, int(elapsed)


def report(label, events, seconds):
    times = {name: [] for name in ("connected", "disconnected", "local", "auth_timeout",
                                   "status16", "scan_failed", "activated", "failed", "thunk", "sme")}
    lost = None
    intervals = []
    for t, name in events:
        if t > seconds or name not in times:
            continue
        times[name].append(t)
        if name == "disconnected" and lost is None and times["connected"]:
            lost = t
        if name == "connected" and lost is not None:
            intervals.append(t - lost)
            lost = None
    print(label, f"first {seconds}s", *(f"{k}={len(v)}" for k, v in times.items()))
    if times["connected"]:
        print(f"  first connection {times['connected'][0]:.2f}s after kernel start")
    if intervals:
        print(f"  completed disconnect gaps={len(intervals)}, mean={statistics.mean(intervals):.2f}s")


previous, previous_end = read_boot(-1)
current, _ = read_boot(0)
end = min(args.seconds, int(time.clock_gettime(time.CLOCK_MONOTONIC)))
common = min(end, previous_end)
report("previous boot", previous, common)
report("current boot", current, common)
if end > common:
    report("current boot (extended)", current, end)
