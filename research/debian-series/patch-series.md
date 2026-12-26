# broadcom-sta 6.30.223.271 — Debian `-30 … -33` vs installed Ubuntu `-29ubuntu1`

Scope: read-only/download-only research. Nothing under `/usr`, `/var/lib/dkms`, `/lib/modules` or
`/etc` was modified; all patch tests ran on copies inside this directory (`work/installed-tree`,
`work/chain-test`). Kernel modules were not loaded/unloaded and no packages were installed.

Host baseline: Ubuntu 26.04 ("Resolute"), kernel `7.0.0-48-generic` (+ `7.0.0-44-generic`),
installed source tree `/usr/src/broadcom-sta-6.30.223.271`, package
`broadcom-sta-dkms 6.30.223.271-29ubuntu1`.

---

## 1. Downloads and verification

| Rev | URL used | File (size) | SHA256 vs `.dsc` |
|---|---|---|---|
| `-33` | `https://deb.debian.org/debian/pool/non-free/b/broadcom-sta/` | `broadcom-sta_6.30.223.271-33.debian.tar.xz` (42276) | match `0df0e46d17a6237bc4e1f2aadde127e56ac460d92c633f60972cfb19d24b92b2` |
| `-32` | `snapshot.debian.org/archive/debian/20260819T030017Z/pool/non-free/b/broadcom-sta/` | 41776 bytes | match `9bb7bffcccc66cc674153a216c5970d96dca6ac1219e820e7d9abdafd5b855b0` |
| `-31` | `snapshot.debian.org/archive/debian/20260725T022617Z/…` | 41760 bytes | match `84f47c6402f9c5539436d3b53ba348c342865fa55168cca2b335be6fd94666b5` |
| `-30` | `snapshot.debian.org/archive/debian/20260624T082759Z/…` | 41048 bytes | match `40bbea3444f46e7e767a3e965fa5fc4de935ba597f31f668fee747c10a50a4a8` |
| `-29ubuntu1` (baseline) | reused local pristine copy in `/home/timothy/broadcom-driver-backup/20261226T041905Z/pristine-packages/` | 40584 bytes | match `7f3cba3b49ee83e38b907dc6d5c53f5d8032113efb92c88b9a3d293b41b271cb` |

* All four `.dsc` files were fetched too. The shared upstream tarball
  `broadcom-sta_6.30.223.271.orig.tar.xz` has the same SHA256 (`8b539f17…`) in Debian `-30…-33`
  and in the installed Ubuntu package, so all revisions build on identical upstream sources.
* `https://salsa.debian.org/broadcom-sta-team/broadcom-sta` cloned successfully (branch `debian`).
  Tags exist for `debian/6.30.223.271-25 … -33`. `-33` is the newest Debian revision: max tag =
  `debian/6.30.223.271-33`, and `git log debian/6.30.223.271-33..origin/debian` is empty (branch
  head == tagged `-33`), so there is no unreleased kernel-7.x work in git.
* Debian's current pool only carries `-33` (plus `-29~bpo12+1`, `-30~bpo13+1`); `-30/-31/-32`
  exist only on snapshot.debian.org. Everything needed was obtained.
* The two upstream patch files cited in the Debian changelog were fetched for cross-checking into
  `reference/gh-023-linux702.patch` and `reference/gh-024-linux704.patch`.

## 2. Series length per revision (quilt order = `debian/patches/series`)

| Revision | Patches in series | Appended vs previous |
|---|---|---|
| Debian `-29` (base of installed pkg) | 44 | ends at `44-wl-Do-not-flush-system-wide-queue.patch` |
| Ubuntu `-29ubuntu1` (installed) | **45** | `+ 45-broadcom-wl-fix-linux-6.5.patch` |
| Debian `-30` | 46 | `+ 46-linux71.patch` |
| Debian `-31` (experimental) | 47 | `+ 47-linux72.patch` |
| Debian `-32` (unstable) | 47 | none (upload-only, byte-identical patch set to `-31`) |
| Debian `-33` (newest, unstable) | 48 | `+ 48-linux74.patch` |

Every shared patch file is byte-identical across `-30 → -33` (`cmp` over the union of series showed
zero differences). The installed Ubuntu tree's first 44 patches are byte-identical to Debian `-29`.

## 3. Full patch table (order as in `-33/series`)

Legend: `A` present in installed Ubuntu `-29ubuntu1` series, `D` present in Debian rev(s).
"Files" from each patch's own diffstat.

| # | File | Purpose (from headers/content) | Main files touched | Revs present | Provenance notes |
|---|---|---|---|---|---|
| 01 | `01-shipped-module.patch` | Pick the shipped precompiled `wlc_hybrid.o_*` per kernel arch (`CONFIG_X86_32`) in Makefile | `Makefile` (implied) | A, all D | Ben Hutchings, bugs.debian.org/651787 |
| 02 | `02-Parse-KERNELRELEASE-into-VERSION-PATCHLEVEL-and-SUBLEV.patch` | Derive VERSION/PATCHLEVEL/SUBLEVEL from `KERNELRELEASE` so the Makefile's kernel-version tests work | Makefile, dkms glue (2 files) | A, all D | Roger Shimizu |
| 03 | `03-rename-to-wlan0.patch` | Rename the wireless device to `wlan*` naming | `wl_linux.c` (+1) | A, all D | bugs.debian.org/648169 |
| 04 | `04-user_ioctl.patch` | Let normal (non-root) users send ioctl requests | `wl_linux.c` | A, all D | bugs.debian.org/672677 |
| 05 | `05-remove-time-and-date-macros.patch` | Drop `__TIME__`/`__DATE__` (reproducible builds) | `wl_linux.c` | A, all D | bugs.debian.org/752864, 754434 |
| 06 | `06-…-linux-3.18-null-pointer-crash.patch` | Fix null-pointer crash seen with Linux 3.18+ | `wl_linux.c` | A, all D | bugs.debian.org/773713 |
| 07 | `07-rdtscl.patch` | Use `rdtsc()` instead of removed `rdtcls64` for kernels ≥ 4.3 | `shared/linux_osl.c` | A, all D | bugs.debian.org/808954 |
| 08 | `08-linux47.patch` | Kernel-4.7 build fix: `NL80211_BAND_*` vs `IEEE80211_BAND_*` mapping | `wl/sys/wl_cfg80211_hybrid.c` | A, all D | Arch archlinuxcn broadcom-wl-dkms |
| 09 | `09-linux48.patch` | Kernel-4.8 build fix | `wl_cfg80211_hybrid.c` | A, all D | bugs.debian.org/839629 |
| 10 | `10-fix-kernel-warnings.patch` | Silence/repair kernel warning fallout (large cfg80211 rework) | `wl_cfg80211_hybrid.c` | A, all D | bugs.debian.org/843387 |
| 11 | `11-linux411.patch` | Compile fix for kernel 4.11+ | `wl_cfg80211_hybrid.c`, `wl_linux.c` | A, all D | bugs.debian.org/861807 |
| 12 | `12-linux412.patch` | Kernel-4.12 build fix | `wl_cfg80211_hybrid.c` | A, all D | bugs.debian.org/867258 |
| 13 | `13-linux414.patch` | Kernel-4.14 fix (dma/`linux_osl`) | `shared/linux_osl.c` (amd64+i386) | A, all D | bugs.debian.org/885885 |
| 14 | `14-linux415.patch` | Kernel-4.15 fix | `wl_linux.c` | A, all D | bugs.debian.org/885885 |
| 15 | `15-linux51.patch` | Kernel 5.1+: replace deprecated `get_ds()` | `wl_cfg80211_hybrid.c` (amd64+i386) | A, all D | bugs.debian.org/928754, 934677 |
| 16 | `16-linux56.patch` | Kernel 5.6 fixes | `shared/linux_osl.c`, `wl_linux.c` (amd64+i386) | A, all D | salsa MR !1 |
| 17 | `17-Get-rid-of-get_fs-set_fs-calls.patch` | Remove removed-API `get_fs`/`set_fs` usage | `wl_cfg80211_hybrid.c`, `wl_iw.c`, `wl_linux.[ch]`, `wlc_pub.h` | A, all D | joanbm gist |
| 18 | `18-wl-Make-sure-power_mgmt-settings-are-honored.patch` | Honour `power_mgmt` settings (transmit power behaviour) | `wl_cfg80211_hybrid.c` | A, all D | Diego Escalante Urrelo |
| 19 | `19-wl-Fix-get-set-values-for-tx_power.patch` | Fix get/set values for `tx_power` | `wl_cfg80211_hybrid.c`, `wl_linux.c` | A, all D | Diego Escalante Urrelo |
| 20 | `20-wl-Fix-mac-address-setting.patch` | Fix MAC address setting | `wl_linux.c` | A, all D | Diego Escalante Urrelo |
| 21 | `21-wl-Fix-misleading-indentation.patch` | Fix misleading indentation (gcc warnings) | `wl_linux.c` | A, all D | Diego Escalante Urrelo |
| 22 | `22-wl-Fix-fall-through-warnings.patch` | Silence fall-through warnings | `wl_cfg80211_hybrid.c` | A, all D | Diego Escalante Urrelo |
| 23 | `23-wl-Avoid-disconnecting-invalid-interface.patch` | Avoid disconnecting an invalid interface (robustness of teardown) | `wl_cfg80211_hybrid.c` | A, all D | Diego Escalante Urrelo |
| 24 | `24-wl-Use-the-right-enums-for-cfg80211_get_bss.patch` | Pass correct band/security enums to `cfg80211_get_bss` | `wl_cfg80211_hybrid.c` | A, all D | Diego Escalante Urrelo |
| 25 | `25-linux518.patch` | Kernel ≥ 5.18 DMA API changes (`dma_alloc/free_coherent`, `DMA_TO_DEVICE`) | `shared/linux_osl.c` | A, all D | Eduard Bloch |
| 26 | `26-linux600.patch` | Kernel ≥ 6.0 `cfg80211_roam_info` MLO/MLD API compat (`links[0]`) | `wl_cfg80211_hybrid.c` | A, all D | Antoine Cotten |
| 27 | `27-wl-Update-for-linux-5.17-deprecations.patch` | Linux 5.17+ deprecation fixes | `wl_linux.c` | A, all D | Eduard Bloch |
| 28 | `28-linux601.patch` | Kernel ≥ 6.1 key-handler prototypes (`config_default_key`, `add_key` with `link_id`, `unicast`/`multicast`) | `wl_cfg80211_hybrid.c` | A, all D | heftig (Arch) |
| 29 | `29-fix-version-parsing.patch` | Fix detection of `LINUXVER_WEXT_ONLY` in the build logic | Makefile | A, all D | Andreas Beckmann |
| 30 | `30-6.12-unaligned-header-location.patch` | Kernel ≥ 6.12: include `<linux/unaligned.h>` from its new location | `wl_linux.c` (amd64+i386) | A, all D | Eduard Bloch |
| 31 | `31-build-Provide-local-lib80211.h-header.patch` | Ship a local `lib80211.h` (kernel dropped it) + `linuxver.h` glue | `include/lib80211.h`, `include/linuxver.h` | A, all D | Diego Escalante Urrelo |
| 32 | `32-Prepare-for-6.14.0-rc6.patch` | Kernel ≥ 6.14 `get_tx_power` prototype (`wireless_dev *wdev`, `link_id`) | `wl_cfg80211_hybrid.c` | A, all D | Eduard Bloch |
| 33 | `33-wl-Add-explanation-for-IBT-warnings-in-newer-kernels.patch` | Documentation-only: explain IBT warnings | `wl_linux.c` | A, all D | Diego Escalante Urrelo |
| 34 | `34-wl-Remove-redefinition-warning-for-isprint.patch` | Remove `isprint` redefinition warning | `wl_iw.h` | A, all D | Diego Escalante Urrelo |
| 35 | `35-wl-Use-kernel-keyword-for-fallthrough.patch` | Use the kernel `fallthrough` keyword | `wl_cfg80211_hybrid.c` | A, all D | Diego Escalante Urrelo |
| 36 | `36-wl-Add-missing-braces-as-recommended-by-gcc.patch` | Add braces recommended by gcc | `wl_linux.c` | A, all D | Diego Escalante Urrelo |
| 37 | `37-wl-Fix-memcpy-field-spanning-write-warning.patch` | Fix `memcpy()` field-spanning write warning | `wl_cfg80211_hybrid.h` | A, all D | Diego Escalante Urrelo |
| 38 | `38-build-don-t-use-deprecated-EXTRA_-FLAGS.patch` | Stop using deprecated `EXTRA_*FLAGS` in the build | Makefile(s), 2 files | A, all D | You-Sheng Yang |
| 39 | `39-wl-use-timer_delete-for-kernel-6.15.patch` | Kernel ≥ 6.15: use `timer_delete()` | `include/linuxver.h`, `wl_linux.c` (amd64+i386) | A, all D | You-Sheng Yang |
| 40 | `40-wl-add-MODULE_DESCRIPTION.patch` | Add `MODULE_DESCRIPTION` (new lint requirement) | `wl_linux.c` (amd64+i386) | A, all D | You-Sheng Yang |
| 41 | `41-wl-use-timer_container_of-for-kernel-6.16.patch` | Kernel ≥ 6.16: use `timer_container_of()` | `wl_linux.c` | A, all D | You-Sheng Yang |
| 42 | `42-build-dirty-fix-for-the-linking.patch` | Work around objtool failing on `wl.o` which embeds the proprietary `wlc_hybrid.o_shipped` blob ("objtool: Always fail on fatal errors", Linux ≥ 6.15); disables objtool, own-risk hack | `Makefile` | A, all D | rosh; derived from Arch `020-linux615.patch`. **Caveat noted inside the patch text itself.** |
| 43 | `43-wl-Adapt-to-linux-6.17-cfg80211-changes.patch` | Kernel ≥ 6.17 cfg80211 changes | `wl_cfg80211_hybrid.c` | A, all D | Diego Escalante Urrelo; Debian `-29` changelog "Fix build for linux-6.17" (Closes #1106546, #1119951) |
| 44 | `44-wl-Do-not-flush-system-wide-queue.patch` | Guard `flush_scheduled_work()` for kernels < 6.13 ("new kernel warning starting in 6.17") | `wl_linux.c` | A, all D | Diego Escalante Urrelo; **wireless-behaviour relevant: it removes a shutdown-time system-wide queue flush** |
| 45 | `45-broadcom-wl-fix-linux-6.5.patch` | Kernels ≥ ~6.5 compat: convert `[1]` pseudo-flexible arrays to real flexible array members (`data[]`, `bss_info[]`, `pmkid[]`, …) and fix the `kzalloc()` size arithmetic in `wl_cfg80211_hybrid.c` | `include/bcmutils.h`, `include/wlioctl.h`, `wl_cfg80211_hybrid.[ch]`, `wl_iw.c` (5 files) | A (Ubuntu) and Debian `-30…-33`; **absent from Debian `-29`** | **Origin: Ubuntu Launchpad attachment** (`Origin: backport, bugs.launchpad.net/ubuntu/…/bug/2030978/...broadcom-wl-fix-linux-6.5.patch`); **NOT unconditional** — no `LINUX_VERSION_CODE` gate, applies to every kernel. See §5 for Ubuntu-only status. |
| 46 | `46-linux71.patch` | **Kernel ≥ 7.1 build fix**: `get_station`, `add_key`, `del_key`, `get_key` prototypes switch from `net_device *`/`bool pairwise` to `struct wireless_dev *wdev` + `int link_id` (new `#elif LINUX_VERSION_CODE >= KERNEL_VERSION(7, 1, 0)` branches) | `wl/sys/wl_cfg80211_hybrid.c` (+48/-4) | `-30`, `-31`, `-32`, `-33` only | Joshua Gatley-Dewing; Debian changelog "fix build for linux-7.1 (Closes: #1136423)"; own note "Probably unhelpfull, but this allowed dkms to build on kernel 7.1" |
| 47 | `47-linux72.patch` | **Kernel ≥ 7.2 build fix**: `strncpy()` was removed from the kernel → `strscpy()` in `osl_debug_malloc`, `osl_strncpy`, and `dev->name` / `info->version` copies in `wl_linux.c` | `shared/linux_osl.c`, `wl/sys/wl_linux.c` (+26) | `-31`, `-32`, `-33` | Joan Bruguera Micó; changelog: based on joanbm `patches/023-linux702.patch`. Content equals upstream file except added "Rel. commit …" provenance comments (diff verified). |
| 48 | `48-linux74.patch` | **Kernel ≥ 7.4 build fix**: cfg80211 "Control Integrity Protocol (CIP)" key APIs (`enum nl80211_key_type`, no `pairwise`) for `add/del/get_key`, and drop `.ndo_do_ioctl = wl_ioctl` ("net: remove ndo_do_ioctl handler") | `wl/sys/wl_cfg80211_hybrid.c`, `wl/sys/wl_linux.c` (+41/-4) | `-33` only | Joan Bruguera Micó; changelog cites joanbm `patches/024-linux704.patch`; **byte-identical +/- content to that upstream file** (verified in `reference/gh-024-linux704.patch`) |

## 4. Exact set difference vs the installed `-29ubuntu1` series

Files present in Debian `-30/-31/-32/-33` but **absent** from the installed Ubuntu series:

| File | First Debian rev having it | Also in | Purpose for kernel ≥7.x builds |
|---|---|---|---|
| `46-linux71.patch` | `-30` | `-31`, `-32`, `-33` | 7.1+ cfg80211 prototype change (`wireless_dev`/`link_id`) — without it the driver fails to compile on 7.1+ |
| `47-linux72.patch` | `-31` | `-32`, `-33` | 7.2+ removal of kernel `strncpy()` — without it compilation fails on 7.2+ |
| `48-linux74.patch` | `-33` | – | 7.4+ CIP key APIs + `ndo_do_ioctl` removal — without it compilation fails on 7.4+ |

Not a *missing* file, but worth flagging: `45-broadcom-wl-fix-linux-6.5.patch` exists in **both** the
installed Ubuntu series and Debian `-30…-33`, yet the bytes differ. The diff is limited to git blob
hash lines (`index dde162a..36fcd79` vs `3cd1eab..26e10b1`) and two hunk-offset numbers
(`@@ -1620,7` → `-1622,7`, `@@ -2028,7` → `-2030,7`): Debian re-exported the same patch against a
slightly different base. Functionally equivalent; no action needed.

### Are they already present in `/usr/src/broadcom-sta-6.30.223.271`? — No.

Tests ran on `work/installed-tree`, a copy of the installed tree (`cp -a`, installed tree untouched).
The DKMS tree layout is `<pkg>/src/…` (per `debian/rules`: `cp -a amd64/* debian/tmp/`), so these patches
need **`-p2`**, not `-p1`.

* `grep -rn 'KERNEL_VERSION(7' src | wc -l` → **0** (no 7.x guard anywhere).
* `grep -c 'strscpy' src/shared/linux_osl.c` → **0**; `pci_alloc_irq_vectors` in `wl_linux.c` → 0.
* Forward dry-run results (`patch -p2 --dry-run`):
  * `46-linux71.patch` → applies cleanly, hunks land with +7 line offsets.
  * `47-linux72.patch` → applies cleanly, `linux_osl.c` clean; `wl_linux.c` hunks at +23/+25/+28 offsets.
  * `48-linux74.patch` standalone → **4/4 hunks FAILED** in `wl_cfg80211_hybrid.c` (the `wl_linux.c` hunk
    applies). It is **order-dependent**: it rewrites the `#if … >= KERNEL_VERSION(7, 1, 0)` block that only
    exists after patch 46. Applying `46` then `47` for real (in `work/chain-test`) makes `48` apply cleanly
    (hunks at +18 offsets; `wl_linux.c` at -3).
* Reverse dry-runs of all three report "Unreversed patch detected", i.e. none is pre-applied.

So the required, sufficient addition order onto the installed tree is exactly:
`46-linux71.patch` → `47-linux72.patch` → `48-linux74.patch`.

### Local (non-package) modifications found in the installed tree

Diffing the installed tree against a pristine reconstruction (`orig.tar.xz` + all 45 `-29ubuntu1`
patches applied with `patch -p1`, zero failures; see `work/ref/...`) shows only two source files differ:

* `src/wl/sys/wl_linux.c`: adds `wlc_iovar_setint(... "mpc", 0)`, `"roam_off", 1`, `"bcn_timeout", 20`.
* `src/wl/sys/wl_cfg80211_hybrid.c`: connect-state/roaming rework — `test_and_clear_bit(WL_STATUS_CONNECTING/CONNECTED)`
  guards with `cfg80211_connect_result`/`cfg80211_disconnected`, `sme->bssid`/`sme->channel` handling in the
  join path, a restructured local `cfg80211_roam_info` block (now including `.channel`), and
  `wl_dev_intvar_set` of `roam_off`/`bcn_timeout`/`mpc`. None of these regions collide with patches 46/47/48,
  which is why the offsets above are small.
* `<installed>/patches/bcm4360-msi.patch` (PCI MSI IRQ vectors) is **not** part of any Debian or Ubuntu
  revision: `grep -rl 'PCI_IRQ_MSI' src/rev-*/debian/patches/` returns nothing, and it is absent from
  every `series`. It is applied only at DKMS build time — visible in
  `/var/lib/dkms/broadcom-sta/6.30.223.271/7.0.0-48-generic/x86_64/log/make.log`
  ("Applying patch bcm4360-msi.patch … # command: patch -p1 < ./patches/bcm4360-msi.patch"), and it is **not**
  applied to the `/usr/src` copy itself.

## 5. Ubuntu-only vs Debian patches (as-of `-29` generation)

* `45-broadcom-wl-fix-linux-6.5.patch` is the **only** Ubuntu-introduced patch: Ubuntu `-29ubuntu1`
  = Debian `-29`'s 44 byte-identical patches **+ that one file**. Confirmed two ways: `git ls-tree
  debian/6.30.223.271-29:debian/patches` has no `45-*`, and every shared file compares equal.
* As of Debian `-30` it is no longer Ubuntu-only — Debian re-imported it (changelog `30~exp1`:
  "Re-introduced missed patch for LP: #2030978 (LP: #2143839)"). Conversely, Debian `-29` alone would *not*
  build on kernels ≥ ~6.5; both the installed Ubuntu package and Debian `-30…-33` do carry that fix.
* Nothing in Debian `-30…-33` is Ubuntu-specific; the three new files (`46/47/48`) are pure Debian.

## 6. What actually matters for a kernel **7.0** build (evidence, not speculation)

Gating: `46` → `KERNEL_VERSION(7, 1, 0)`; `47` → `KERNEL_VERSION(7, 2, 0)`;
`48` → `KERNEL_VERSION(7, 4, 0)`. For `LINUX_VERSION_CODE` of a 7.0.x kernel all three conditions are
false, so on this host's kernels they change **nothing** — consistent with the observed builds:

* `/var/lib/dkms/.../7.0.0-44-generic/x86_64/log/make.log`: `# exit code: 0` (Dec 19), only two
  cosmetic `-Wempty-body` warnings in `wl_linux.c`.
* `/var/lib/dkms/.../7.0.0-48-generic/x86_64/log/make.log`: `# exit code: 0` (Dec 23).

Header evidence from the currently installed 7.0.0-48 headers (`/usr/src/linux-headers-7.0.0-48`, which
`/usr/lib/modules/7.0.0-48-generic/build` symlinks to):

* `strncpy()` is still declared (`include/linux/string.h:71 extern char * strncpy(...)`) → patch 47 is
  not needed at 7.0, matching its ≥7.2 gate.
* `.ndo_do_ioctl` still exists in `include/linux/netdevice.h:1453` → the 48 guard (`< KERNEL_VERSION(7, 4, 0)`)
  correctly keeps it at 7.0.
* The CIP machinery is not present as such: `enum nl80211_key_type` in these headers is the pre-existing
  802.11 enum used by `cfg80211_michael_mic_failure` (`include/net/cfg80211.h:8264`,
  `include/uapi/linux/nl80211.h:5592`), and no CIP `wificfg` type appears anywhere → patch 48 inert at 7.0.

Consequence: patches 46/47/48 are **forward-compatibility insurance** for the kernel line Ubuntu 26.04
will roll out next (7.1, then 7.2, then 7.4). Without them, DKMS breaks at the first such upgrade — with only
`45` present, as installed. Patch `44` (already in the baseline) is the one already-present stability-relevant
change (`flush_scheduled_work()` guard); nothing in `-30…-33` adds a wireless *behaviour* fix beyond compile
compatibility, and `-31/-32` add no behavioural change relative to `-30`.

## 7. Files produced here

* `patch-series.md` — this file.
* `changelogs.md` — verbatim changelog stanzas for `-33`, `-32`, `-31`, `-30` (+ the `-30~exp1` entry that
  actually introduced 45/46), plus Debian `-29` and the Ubuntu `-29ubuntu1` baseline entries.
* `new-patches/rev-30__46-linux71.patch`, `new-patches/rev-31__47-linux72.patch`,
  `new-patches/rev-33__48-linux74.patch` (the last one also byte-identical in `-32`; md5 `9986e49b…` matches
  the `-32` copy).
* `reference/debian-rev30__45-broadcom-wl-fix-linux-6.5.patch` (Debian's re-exported variant),
  `reference/gh-023-linux702.patch`, `reference/gh-024-linux704.patch`.
* `dl/` (dsc + debian tars + salsa clone) and `src/rev-{29u1,30,31,32,33}/`, `work/ref|installed-tree|chain-test`.

## 8. Not verified / caveats

* No claim is made about *when* each kernel API change landed upstream: the gates come from the patch text
  (`7,1,0`/`7,2,0`/`7,4,0`) and are corroborated by the installed 7.0.0-48 headers only. Kernel 7.1/7.2/7.4
  trees were not downloaded or built, so the failure modes for those kernels are asserted from patch content,
  not reproduced.
* Patch `46` carries its author's own warning: "Probably unhelpfull, but this allowed dkms to build on kernel 7.1" —
  i.e. it makes compilation succeed; runtime correctness on 7.1+ is **not** demonstrated by anything I read.
* Patch `42` explicitly disables objtool for `wl.o` ("Disable it, at your own risk") because of the embedded
  proprietary blob; this weakens kernel security-feature validation and is inherited by both installed and
  Debian trees — noted for completeness, not introduced by `-30…-33`.
* I did not check whether an Ubuntu revision newer than `-29ubuntu1` exists (Launchpad was not queried), and
  no bug-tracker pages were fetched; bug numbers (`#1155588`, `#1136423`, LP #2030978/2143839) are quoted from
  the downloaded changelogs/`Origin:` headers only.
* Debian `-31` lives in *experimental*; `-32` and `-33` are in unstable, with `-33` newest (verified via tags,
  branch head, and pool listing).
