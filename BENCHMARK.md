# wls5 baseline

Run `./test-driver.sh` offline to check the saved journals. `./benchmark-driver.sh`
prints just the counters. Both use `./collect-diagnostics.sh`, which defaults to
`~/broadcom-driver-backup/20261226T041905Z/logs`. Pass another saved log
directory to the collector to compare captures in the same format.

Only NetworkManager `device (wls5):` messages and supplicant `wls5: CTRL-EVENT-`
messages are counted. A missing source or no matching records fails the check.
These are message counts across the capture, including retries and intentional
disconnects. Reason and local-generation counts overlap. Do not add counts
across services or infer driver faults from them. Compare equal observation
windows under similar workloads; the snapshot alone gives no uptime denominator.

Snapshot `20261226T041905Z`: 60 successful and 52 failed activations;
41 transitions from activated to failed. The supplicant logged 78 connections,
306 disconnects (232 marked locally generated), 35 association rejections,
46 failed scans and 88 temporary network disable events. There were 133 authentication
timeout messages and 35 status-16 reports. These counts may describe overlapping
attempts. The historical trace spans different builds. See below for the matched
hardware trial.

At 2026-12-26 07:35:36 UTC (16,289 seconds uptime), the current -48 boot
logged 4 connections, 10 disconnects (8 locally generated), 4 authentication
timeouts, 8 status-16 reports, zero scan failures and one each of the thunk
and sme.c:845 warnings. Running srcversion `17EE991266391486EE9A1FD` matches
an isolated stock Ubuntu plus MSI build. The -48 file on disk is different:
`1FD04EB43C22478AEA12D29`. Do not attribute this boot to the local source edits.

## First controlled observation after installation

`python3 compare-boots.py` reads the first 120 seconds of each of the previous
and current boots using journal monotonic timestamps. Dec 26 trial on -48:

| Metric | Previous -48 | Candidate -48 |
|---|---:|---:|
| First wls5 connection since kernel start | 19.97 s | 19.48 s |
| Successful NetworkManager activations | 1 | 1 |
| Disconnects / auth timeouts / status 16 | 0 / 0 / 0 | 0 / 0 / 0 |
| All association rejections | 0 | 1 (status 1) |
| Return-thunk warnings | 1 | 0 |
| sme.c warnings | 0 | 0 |

Boot timing includes userspace startup. One sample per build cannot establish a
speed difference. Both windows predate the historical sme.c warning at about
31 minutes. `compare-boots.py --pin` recorded this specific boot pair once in
`build/trial-boots.json` (private, ignored by Git). Subsequent reports use those
boots even after a restart. If the trial ends, the report stops at the last
available boot record. Missing retained logs can invalidate the comparison.
The five-hour checkpoint is complete. The separate 24-hour review remains scheduled.

## Matched five-hour results (z840.1) — 26 December 2026

`python3 compare-boots.py --seconds 18000` covered **18,000/18,000 monotonic
seconds on each boot**. The candidate reconnected sooner but lost association
more often. The early 4,740-second comparison understated the interruption count:
eight of the nine candidate gaps occurred later.

| Metric | Ubuntu + MSI | z840.1 |
|---|---:|---:|
| Connections | 4 | 10 |
| Disconnect notifications (marked local) | 10 (8) | 12 (5) |
| Completed gaps / open at cutoff | 3 / 0 | 9 / 0 |
| Mean / median gap (s) | 57.77 / 28.73 | 11.32 / 10.73 |
| Longest gap (s) | 140.04 | 21.33 |
| Total time in gaps (s, before rounding individual gaps) | 173.30 | 101.87 |
| Authentication timeouts | 4 | 3 |
| Association rejections | 8 (all status 16) | 13 (all status 1) |
| NetworkManager activations: successful / failed | 4 / 1 | 5 / 4 |
| Exits from activated: unmanaged / user-requested / supplicant-timeout | 1 / 1 / 1 | 0 / 0 / 4 |
| Scan failures | 0 | 0 |
| Kernel `WARNING:` messages | 2 | 0 |
| Return-thunk / sme.c warnings | 1 / 1 | 0 / 0 |
| Signal monitoring warnings (all interfaces) | 2 | 10 |

Candidate gaps in chronological order (seconds): 1.05, 20.23, 7.70, 1.27,
17.27, 10.73, 2.23, 20.05, 21.33. Each of the four longest included a
NetworkManager supplicant timeout and a failed activation. The earlier baseline
included two management transitions detailed below; workloads were uncontrolled.
One long baseline gap dominates the total.

The kernel warnings did not recur. Wireless instability persists. Changed
failure reporting can shift rejection codes (see [ROOT_CAUSE.md](ROOT_CAUSE.md)),
so zero status-16 events cannot establish that authentication is fixed.
Investigate repeated timeouts and status-1 rejections in the 24-hour review
before selecting another driver change. These logs cannot establish which side
initiated a disconnect, throughput, or continuity of IP traffic.

### Five-hour z840.2 comparison — 26 December 2026

`python3 compare-boots.py --z840-2 --seconds 18000 --baseline` covered
**18,000/18,000 monotonic seconds on all three boots**. No window was interrupted:
each boot has journal records through the full five hours and no gap was open at
the cutoff. The pinned boot triple was reused, not reselected.

| Metric | Ubuntu + MSI | z840.1 | z840.2 |
|---|---:|---:|---:|
| Connections | 4 | 10 | 4 |
| Disconnect notifications (marked local) | 10 (8) | 12 (5) | 4 (1) |
| Completed gaps / open at cutoff | 3 / 0 | 9 / 0 | 3 / 0 |
| Mean / median gap (s) | 57.77 / 28.73 | 11.32 / 10.73 | 24.98 / 12.06 |
| Longest gap (s) | 140.04 | 21.33 | 54.69 |
| Total time in gaps (s) | 173.30 | 101.87 | 74.95 |
| Authentication timeouts | 4 | 3 | 1 |
| Association rejections | 8 (status 16) | 13 (status 1) | 8 (status 1) |
| Driver association-request failures | 0 | 0 | 0 |
| Unrecovered stall inside the window | none | none | none |
| NetworkManager activations: successful / failed | 4 / 1 | 5 / 4 | 2 / 1 |
| Exits from activated state | 3 (unmanaged, user-requested, supplicant-timeout) | 4 (supplicant-timeout) | 0 |
| Scan failures | 0 | 0 | 0 |
| Kernel `WARNING:` messages | 2 | 0 | 0 |
| Return-thunk / sme.c warnings | 1 / 1 | 0 / 0 | 0 / 0 |
| Signal monitoring warnings (all interfaces) | 2 | 10 | 4 |

z840.2 gaps, chronological: **12.06 s** at 1515.33 s after boot (two status-1
rejections), **54.69 s** at 12706.58 s (two authentication timeouts and five
status-1 rejections spread across supplicant retry rounds, including temporary
disable and re-enable cycles), and **8.20 s** at 13735.34 s (one status-1
rejection). All three ended in a successful connection, so retries were never
blocked inside this window. The z840.1 stall described below began outside the
five-hour limit and is not part of these aggregates.

Within five hours z840.2 improves on both earlier drivers for association churn
(4 vs 12 disconnect notifications), authentication timeouts (1 vs 3-4) and total
disconnected time (74.95 s). It recorded no driver request failure, one failed
activation, and no kernel warning of any kind. Its one long episode still needed
54.69 s to recover, so instability is reduced rather than removed. Workloads
were uncontrolled; these logs cannot attribute a gap to the radio, the access
point or the driver, and cannot measure IP-level impact.

### Baseline timing and 24-hour comparison method

`python3 compare-boots.py --seconds 86400 --baseline` limits the paired window
to 18,000 seconds, excluding the previous boot's final partial hour and shutdown.
The previous boot logged 4 connections, 10 disconnect messages (8 local),
4 authentication timeouts, 8 status-16 reports, 4 successful activations,
1 failed activation, 1 return-thunk warning and 1 sme.c warning in that window.
Two unscoped signal monitoring warnings were logged by the supplicant.

Counting from the first disconnect after a connection until the next connection
collapses repeated retries into three gaps. These measure supplicant association,
not IP reachability or the duration of RDP interruption.

| Start after boot | Gap | Nearby NetworkManager transition |
|---|---:|---|
| 446.70 s | 28.73 s | unmanaged at 446.62 s |
| 632.02 s | 4.52 s | user-requested at 631.97 s |
| 1794.16 s | 140.04 s | supplicant-timeout at 1809.00 s |

Mean 57.77 s, median 28.73 s. Only the third gap coincided with a supplicant
timeout. The sme.c warning came at 1889.54 s during that gap. Event timings
establish correlation only. Do not classify all ten messages as spontaneous drops.

At 281 seconds, both boots had one connection and no disconnects or timeouts.
The candidate had no kernel warnings and one unscoped signal monitoring warning.
The old boot's first gap occurred later; this is insufficient evidence of a change
in stability. Any unmatched gap at the cutoff is reported separately from the mean.

### First matched window spanning an earlier interruption

At 486 seconds, the previous boot had four locally generated disconnect notifications
in one 28.73-second gap, two authentication timeouts, one status-16 event, and one
kernel warning. The candidate had zero of those specific events, one status-1
rejection and one unscoped signal monitoring warning. Both boots therefore had
one association rejection in this window. The candidate connected at 19.476 s,
1.542 s after the rejection. This was an initial join, so there is no candidate
reconnection duration to report. NetworkManager
marked wls5 unmanaged immediately before the previous interruption, with no
equivalent transition in the candidate window. This difference in conditions
precludes attributing the result to the driver.

The candidate's early interface sample showed 42,756 received and 78,709 sent
packets with zero reported RX/TX errors. `wl_linux.c` copies interface counts
from the vendor statistics structure. Its byte counters are 32-bit and can wrap;
the same assignment block does not populate drop counters. A single snapshot
does not establish throughput, end-to-end loss or lack of regressions.

## Interrupted trial: sustained failure before reboot

The z840.1 boot ended at 47,615.008035 seconds of journal coverage (13 h
13 min 35 s). It cannot supply a 24-hour result. Across this boot there were
31 disconnect messages, 26 completed gaps, 10 authentication timeouts, 21
status-1 rejections, 5 successful and 183 failed NetworkManager activations,
and no recorded kernel `WARNING:` messages. The last activation failure fell
in the fractional final second previously excluded by the reporting script.

At 34,213.80 s the supplicant attempted a different access point while still
connected. A timeout followed at 34,213.84 s. From 34,214.75 s through the end
of the journal, 344 association requests failed with no recorded reconnection
(3 h 43 min 20 s). NetworkManager left activated state at 34,229.00 s.
There was no matching supplicant disconnect message, so the average completed
gap of 7.91 s excludes this sustained failure. The outage supersedes the early
stability claims. No IP-level outage duration was measured.

## Optional live check

Only with authorization, run `./benchmark-driver.sh --active PRIVATE_IPV4`
or `./test-driver.sh --active PRIVATE_IPV4`, replacing the placeholder with a
directly connected RFC1918 peer that accepts ICMP. Requires Python 3, iproute2
and iputils ping. Sends up to ten numeric IPv4 pings through wls5 over at most
15 seconds. Reports sent, received and mean round-trip time when available.
The target is visible in process arguments. No scans, reconnects or driver
changes are performed.

Use the same peer, location, access point and workload for repeated trials.
Compare received/sent and mean latency separately. A blocked ICMP reply can
look like loss. This test measures reachability and latency, not throughput.
