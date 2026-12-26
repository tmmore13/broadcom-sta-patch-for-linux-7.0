# Offline validation — 2026-12-26

| Check | 7.0.0-44-generic | 7.0.0-48-generic |
|---|---|---|
| Stock Ubuntu / Debian additions | built / built | built / built |
| Candidate standard / local MSI | built / built | built / built |
| Imported symbols absent from Module.symvers | 0 | 0 |
| Stock and Debian thunk sites covered | 0/228 each | 0/228 each |
| Candidate thunk sites covered, both modes | 227/227 | 227/227 |
| Temporary DKMS build with existing override | pass | pass |
| Offline original source ID matches saved module | A685D17028852A71B9D05FA | 1FD04EB43C22478AEA12D29 |

`test-recovery.sh` rebuilt -44 from the official deb and -48 from the saved local
tree plus MSI. The original modules also pass SHA-256 and vermagic checks.
The candidate MSI srcversion is `84AE1E32380296728D0351A` on both ABIs.
Source identifiers are not binary hashes. Logs include a pahole mismatch;
the two RF-kill compiler warnings disappeared without adding warning suppressions.
`apt-get -s --no-download install ./out/*.deb` proposed one upgrade and zero removals.

`python3 test-events.py` compiles actual source branches from both packages with
stubbed kernel/firmware calls and UBSan. Single synthetic sequences produced:

| Observation | Stock Ubuntu | Candidate |
|---|---:|---:|
| Success despite absent AP entry | 1 | 0 |
| Profile cleared on link-down during join | 1 | 0 |
| Failure completions for two duplicate terminal failure messages | 0 | 1 |

The harness also asserts single success after duplicate link-up and a single candidate
disconnect after deauth plus link-down. It does not simulate locking, real firmware,
wireless authentication or time-dependent outcomes.

The owner ran `sudo ./backup-driver.sh` and reported `BACKUP_VERIFIED=yes
OFFLINE_RECOVERY_READY=yes` for `/root/broadcom-driver-backup/full.20261226T073419Z.xbTACVMC`.
Both saved modules passed the verifier. The owner also confirmed that the saved
-48 initramfs matched the current boot image byte for byte and its wl srcversion
`17EE991266391486EE9A1FD` matched the loaded module. This differs from the
-48 on-disk module. Rollback therefore restores the saved boot images separately.
The owner's installation log reports successful guarded installation, both boot
image updates and successful rollback preflight at 02:09:10 on Dec 26. Independent
checks showed package `6.30.223.271-29ubuntu1+z840.1`, both DKMS instances installed,
both on-disk srcversions `84AE1E32380296728D0351A`, and the guard loaded, enabled
and inactive until next boot. Live wl was still `17EE991266391486EE9A1FD`.
After the owner rebooted, `7.0.0-48-generic` loaded `84AE1E32380296728D0351A`.
NetworkManager activated the manual IPv4 profile, the gateway responded and xrdp
had an established session. The guard removed its startup link and exited successfully.
The experimental package remained installed. No rollback is pending.
No kernel warning or fatal markers were found in the initial post-boot journal.
The optional supplicant signal monitoring warning occurred once.

No actual downgrade, -44 boot, repeated authentication trials, suspend, band or
power tests, throughput benchmarks or long-duration results yet. No speed or
disconnect-rate improvement has been established.

`python3 -B test-guard.py`: seven simulated scenarios passed with mocked clock,
network, systemd, restore and reboot calls. No Wi-Fi triggered recovery at 240 s;
no confirmation at 900 s. Confirmation, transient loss, failure to restore, a
second trial boot and the original installation boot were also checked.
`systemd-analyze verify` accepted the unit. Live preflight found connected wls5,
gateway replies and established xrdp. No real automatic recovery has been exercised.

`python3 test-observation.py`: five synthetic journal tests passed. The CLI
counts all association rejections including missing codes, distinguishes status
16 from 160, and excludes events beyond the cutoff. It
combines repeated disconnect notifications into a single recovery interval,
reports unfinished intervals separately, rejects a missing kernel boot marker,
limits a shortened trial to available records and separates the matched five
hours from a longer candidate observation. These fixtures test the measurement
method only; they do not supply runtime evidence for the candidate.
