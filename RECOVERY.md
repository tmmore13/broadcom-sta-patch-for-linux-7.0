# Z840 Broadcom STA offline rollback

**A partial backup cannot authorize installation or rollback.** Older snapshots are outside this format. Use the explicit path printed by a new backup. Never run unreviewed scripts as root; keep a trusted copy of these three scripts available offline.

## Before any experiment

From this project, `./backup-driver.sh` as a user creates a fresh `partial.*` under `~/broadcom-driver-backup/` (or `BACKUP_ROOT`). It checks the Ubuntu package, local source, MSI patch and override, blacklist, installed dependencies and both signed module files. `./verify-backup.sh PATH` and `./restore-driver.sh --snapshot PATH --dry-run` return **20** after successful partial checks. Any other failure also blocks rollback.

For full protection, the machine owner (`timothy`) must run the following from a local console while the original package is installed, with no package or configuration changes in progress:

```sh
sudo ./backup-driver.sh
snap=/root/broadcom-driver-backup/full.REPLACE_WITH_PRINTED_TIMESTAMP_AND_SUFFIX
sudo ./verify-backup.sh "$snap"
```

Require exit zero and `BACKUP_VERIFIED=yes OFFLINE_RECOVERY_READY=yes`. Keep the exact path. The full snapshot is root-private (700 directory, 600 files). `state.tar` includes **credentials**: netplan, persistent and runtime NetworkManager profiles, plus DKMS state and overrides, modprobe settings, common and generic headers and both initramfs images. Never upload it or extract it over `/`. The scripts collect no journals. Protect earlier snapshots as potentially sensitive too.

Run `sudo ./check-boot-module.sh "$snap"` before considering an upgrade. The active
-48 source identifier differs from the saved on-disk file. Regenerating initramfs
from that file alone may change which driver runs after a reboot. Verify the archived
boot copy separately; matching srcversion is evidence of source identity only.

Backup uses the local APT index and the exact Ubuntu amd64 package from the APT cache, the prior `20261226T041905Z/pristine-packages` snapshot or `research/community/baseline/`. Verification uses a pinned Ubuntu APT SHA-256 offline. The manifest detects corruption; authenticity depends on trusted scripts and root-only storage. The root snapshot includes GRUB configuration and the original source with metadata, plus copies of the recovery scripts (invoke using `sudo bash` from their trusted location). `driver.tar` separately normalizes ownership and time for repeatable comparison. `tools.tar` contains package-owned userspace files from the listed build dependencies. These and the header copies are for manual recovery. This targets the same functional OS with installed build tools, signing setup, headers and both kernel trees. It cannot repair a damaged OS.

## Remote trial

The guarded installer requires `--install-with-one-fallback-reboot` and a full
snapshot. This flag explicitly authorizes a single conditional recovery reboot.
It does not initiate the first reboot. Run the installer as a system service so
an interrupted desktop session does not interrupt dpkg. Do not reboot on a
failed or incomplete installation. Inspect `sudo journalctl -u wl-z840-install`
locally. Require the `Guard armed for next boot` message.

On the next boot the local `wl-z840-guard.service` checks NetworkManager,
the wls5 default route and a numeric gateway ping. It initiates rollback after
240 seconds of continuous failure or 900 seconds of boot uptime without explicit
confirmation. A second boot during an unresolved trial also triggers rollback.
The thresholds start recovery; the DKMS rebuild and reboot take additional time.

Reconnect via RDP, verify the network, then run `sudo ./confirm-rdp.sh` from this
project within the deadline to keep the driver. Acceptance requires the trial
module, a live RDP TCP connection, active xrdp and 30 seconds of stable networking.
Wait for `Accepted`. This is a one-time guard. After acceptance or successful
rollback the marker is removed and the unit disabled. It cannot recover a kernel
hang, failure before systemd starts, or damaged backup. If verification or
restoration fails it blocks the automatic reboot. Arrange independent access if
loss of the RDP connection is unacceptable.

## Offline rollback from the experiment only

Use the same `snap` value. The dry run reports a block on the original package. After installing **only** `broadcom-sta-dkms 6.30.223.271-29ubuntu1+z840.1`, review the preflight from a local console. Keep the current session running and check space in `/root`, `/usr`, `/var` and `/boot`.

```sh
sudo ./restore-driver.sh --snapshot "$snap" --dry-run
```

Only after a successful full preflight, the explicit destructive command is:

```sh
sudo ./restore-driver.sh --snapshot "$snap" --apply-z840-rollback
```

Both packages register `broadcom-sta/6.30.223.271`. The package scripts unregister that identity during downgrade. Rollback saves the current files in a new `before.*` directory, unpacks the verified Ubuntu package, restores the original local tree (including edits to `wl_linux.c` and `wl_cfg80211_hybrid.c`), blacklist and `bcm4360-msi.patch` override **before configuration**, then rebuilds for `7.0.0-44-generic` and `7.0.0-48-generic`. The two original binaries differ. Rollback puts each exact saved module back in DKMS and its kernel's module directory, runs depmod and checks module resolution. The residual `7.0.0-30-generic` tree is outside scope.

Installation is pinned to the reviewed package SHA-256. It regenerates both initramfs images and saves a separate root-only receipt and current recovery scripts at `/root/broadcom-driver-backup/trial-${snap##*/}`. Use the project or receipt scripts. **The older scripts inside the original snapshot predate the boot mismatch discovery.** Keep the original backup untouched.

Rollback checks that neither image changed after installation, then restores each saved image byte for byte after package triggers. Obtain explicit approval before applying. It leaves the live module, GRUB settings and network profiles alone. Rollback as a whole is not atomic. On failure or a missing receipt, keep the running module loaded, avoid rebooting, and inspect `dpkg --audit`, `dkms status -m broadcom-sta` and the pre-restore files locally. A partial downgrade may require manual repair; do not bypass the version gate.
