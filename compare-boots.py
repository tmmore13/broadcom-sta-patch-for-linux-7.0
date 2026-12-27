"""Read-only journal comparison. Print counters and timing, never journal text."""
import argparse
import json
import os
import re
from collections import Counter
from pathlib import Path
import statistics
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument("--seconds", type=int, default=120)
parser.add_argument("--baseline", action="store_true", help="also report the first five hours of the previous boot")
parser.add_argument("--pin", action="store_true", help="save this boot pair once for subsequent passive reviews")
parser.add_argument("--z840-2", action="store_true", help="compare the second trial with both earlier boots")
args = parser.parse_args()
if args.seconds < 1 or args.seconds > 86400:
    parser.error("select a window of 1 to 86400 seconds")
pair = Path(__file__).resolve().parent / "build" / "trial-boots.json"
expected = "84AE1E32380296728D0351A"
if args.z840_2:
    expected = "142F2158BAA468AFD5AF57B"
    original, first_trial = json.loads(pair.read_text())
    pair = pair.with_name("trial-boots-z840.2.json")
    if not args.pin and not pair.exists():
        parser.error("pin the z840.2 boot first")
live = Path("/proc/sys/kernel/random/boot_id").read_text().strip().replace("-", "")
if args.pin or not pair.exists():
    if Path("/sys/module/wl/srcversion").read_text().strip() != expected:
        raise SystemExit("Unexpected live source ID; check the boot history before comparing.")
    first = subprocess.check_output(["journalctl", "-b", "-1", "-n", "1", "-o", "json",
                                     "--output-fields=_BOOT_ID", "--no-pager"], text=True)
    boots = [json.loads(first)["_BOOT_ID"], live]
    if args.z840_2:
        if live in (original, first_trial):
            parser.error("expected a separate trial boot")
        boots = [original, live, first_trial]
    if args.pin:
        pair.parent.mkdir(exist_ok=True)
        with os.fdopen(os.open(pair, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600), "w") as f:
            json.dump(boots, f)
else:
    boots = json.loads(pair.read_text())
    if boots[1] == live:
        module = Path("/sys/module/wl/srcversion")
        if not module.exists() or module.read_text().strip() != expected:
            raise SystemExit("Trial module changed; cannot attribute the full boot to the candidate.")


def read_boot(boot):
    cmd = ["journalctl", "-b", str(boot), "--no-pager", "-o", "json",
           "--output-fields=MESSAGE,_TRANSPORT,_SYSTEMD_UNIT"]
    events = []
    elapsed = 0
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
                if "WARNING:" in message:
                    events.append((elapsed, "kernel_warnings"))
            elif unit == "wpa_supplicant.service" and "Failed to enable signal strength" in message:
                events.append((elapsed, "signal_warn_all_ifaces"))
            elif unit == "wpa_supplicant.service" and "wls5: " in message:
                for pattern, name in [("CTRL-EVENT-CONNECTED ", "connected"),
                                      ("Association request to the driver failed", "request_failed"),
                                      ("CTRL-EVENT-DISCONNECTED ", "disconnected"),
                                      ("CTRL-EVENT-SCAN-FAILED", "scan_failed")]:
                    if pattern in message:
                        events.append((elapsed, name))
                if re.search(r'\bwls5: CTRL-EVENT-ASSOC-REJECT(?:\s|$)', message):
                    status = re.search(r'\bstatus_code=(\d{1,5})(?=\s|$)', message)
                    code = status.group(1) if status else "unknown"
                    events.append((elapsed, "reject:" + code))
                    if code == "16":
                        events.append((elapsed, "status16"))
                if "CTRL-EVENT-DISCONNECTED " in message and "locally_generated=1" in message:
                    events.append((elapsed, "local"))
                if "Authentication " in message and "timed out" in message:
                    events.append((elapsed, "auth_timeout"))
            elif unit == "NetworkManager.service" and "device (wls5): " in message:
                if "state change: activated -> failed " in message:
                    events.append((elapsed, "lost_activation"))
                if "Activation: successful" in message:
                    events.append((elapsed, "activated"))
                if "Activation: failed" in message:
                    events.append((elapsed, "failed"))
                if "state change: activated -> " in message:
                    for reason in ("user-requested", "unmanaged", "supplicant-timeout"):
                        if f"'{reason}'" in message:
                            events.append((elapsed, reason))
    if proc.returncode or not any(name == "kernel" for _, name in events):
        raise SystemExit("Missing journal boot start; cannot establish an observation window.")
    return sorted(events), elapsed


def report(label, events, seconds):
    rejects = Counter(name[7:] for t, name in events if t <= seconds and name.startswith("reject:"))
    times = {name: [] for name in ("connected", "disconnected", "local", "auth_timeout",
                                    "status16", "scan_failed", "activated", "failed", "thunk", "sme",
                                    "kernel_warnings", "signal_warn_all_ifaces", "unmanaged",
                                    "user-requested", "supplicant-timeout", "request_failed",
                                    "lost_activation")}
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
    print(label, f"first {seconds:g}s" if seconds == int(seconds) else f"first {seconds:.6f}s",
          *(f"{k}={len(v)}" for k, v in times.items()))
    last_loss = max(times["lost_activation"] + times["request_failed"], default=None)
    restored = max(times["activated"] + times["connected"], default=0)
    if last_loss is not None and last_loss > restored:
        first = min(t for t in times["lost_activation"] + times["request_failed"] if t > restored)
        print(f"  no recorded recovery after activation loss/request failure for {seconds-first:.2f}s")
    print(f"  association rejections={sum(rejects.values())}, by status={dict(rejects)}")
    outcomes = len(times["activated"]) + len(times["failed"])
    if outcomes:
        print(f"  successful NetworkManager activations={len(times['activated'])}/{outcomes} recorded outcomes")
    else:
        print("  no NetworkManager activation outcomes; activation rate unavailable")
    if times["connected"]:
        print(f"  first connection {times['connected'][0]:.2f}s after kernel start")
    if intervals:
        print(f"  completed disconnect gaps={len(intervals)}, mean={statistics.mean(intervals):.2f}s,"
              f" median={statistics.median(intervals):.2f}s, maximum={max(intervals):.2f}s")
    else:
        print("  no completed disconnect gaps; reconnection time unavailable")
    if lost is not None:
        print(f"  unmatched disconnect at cutoff: at least {seconds-lost:.2f}s")
    if not times["connected"]:
        print("  no connection record; verify journal coverage")
    if seconds < 18000:
        print(f"  five-hour comparison pending: {18000-seconds}s outside this window")


previous, previous_end = read_boot(boots[0])
current, trial_end = read_boot(boots[1])
if live == boots[1]:
    trial_end = int(time.clock_gettime(time.CLOCK_MONOTONIC))
else:
    print("Trial boot ended; reporting only through the last available journal record.")
end = min(args.seconds, trial_end)
print(f"Coverage: {int(end) if end == int(end) else end}/{args.seconds} requested monotonic seconds")
common = min(end, previous_end, 18000)  # exclude old boot's shutdown and final partial hour
if args.baseline and previous_end >= 18000 and common < 18000:
    report("previous boot (reference only)", previous, 18000)
if args.z840_2:
    if boots[::2] != [original, first_trial]:
        parser.error("baseline pins changed")
    earlier, earlier_end = read_boot(boots[2])
    common = min(common, earlier_end)
    report("z840.1", earlier, common)
report("Ubuntu + MSI" if args.z840_2 else "previous boot", previous, common)
report("z840.2" if args.z840_2 else "current boot", current, common)
if end > common:
    if args.z840_2 and min(earlier_end, end) > common:
        report("z840.1 matched", earlier, min(earlier_end, end))
        report("z840.2 matched", current, min(earlier_end, end))
    if not args.z840_2 or end > earlier_end:
        report("z840.2 (extended)" if args.z840_2 else "current boot (extended)", current, end)
