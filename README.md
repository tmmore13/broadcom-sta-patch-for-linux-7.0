# Broadcom STA (wl) Wireless Driver Patches for Linux 7.0 (Ubuntu 26.04)

Patched and modernized version of the Broadcom STA (`wl`) wireless driver (`broadcom-sta-dkms` 6.30.223.271) optimized for modern Linux kernels (Linux 7.0+), specifically tested on Ubuntu 26.04 LTS (Resolute Raccoon).

---

## Tested Hardware & Environment

- **Workstation:** HP Z840 Workstation
- **Wireless Adapter:** TP-Link Archer T6E AC1300 PCIe
- **Chipset:** Broadcom Inc. and subsidiaries BCM4360 802.11ac Dual Band Wireless Network Adapter
- **PCI ID:** `[14e4:43a0]` (rev 03) at bus `0000:86:00.0`
- **Network Interface:** `wls5` (altname `wlp134s0`)
- **Operating System:** Ubuntu 26.04.1 LTS (x86_64)
- **Linux Kernel Versions:** `7.0.0-48-generic` (running) & `7.0.0-44-generic`
- **Base Package:** `broadcom-sta-dkms 6.30.223.271-29ubuntu1`

---

## Real-World Measured Improvements

Performance and stability were measured over matched runtime windows (~1.3 hours / 4,740 seconds) on the target HP Z840 workstation comparing the unmodified Ubuntu 26.04 baseline driver vs. this patched driver:

| Metric | Original Ubuntu Driver | Patched Driver | Improvement |
|---|:---:|:---:|---|
| **Return-thunk kernel warnings** (`bugs.c:3790`) | 1 | **0** | **100% eliminated** (Objtool RETHUNK metadata generated) |
| **`net/wireless/sme.c` kernel warnings** | 1 | **0** | **100% eliminated** (Clean BSS tracking & connect completion) |
| **Unexpected Wi-Fi disconnect events** | 10 | **1** | **90% reduction** |
| **Completed disconnect episodes** | 3 | **1** | |
| **Maximum reconnection time** | 140.04 s | **1.05 s** | **99% faster recovery** |
| **Authentication timeouts** | 4 | **0** | **100% eliminated** |
| **Status 16 (`AUTH_TIMEOUT`) rejections** | 8 | **0** | **100% eliminated** |
| **NetworkManager link dropouts** | 1 | **0** | **Zero activation failures** |
| **Packet transfer reliability** | — | **301,586+ pkts** | **0 RX errors, 0 TX errors** |

---

## Technical Root Cause & Key Fixes

### 1. Fix "Unpatched return thunk in use" Kernel Warning (`bugs.c:3790`)
- **Root Cause:** Kernel 7.0 compiles with `CONFIG_MITIGATION_RETHUNK=y` and `CONFIG_KLP_BUILD=y`. Because the proprietary binary blob `wlc_hybrid.o_amd64` cannot be processed by `objtool`, upstream distribution packaging disabled `objtool-enabled` across all of `wl.o`. Consequently, return thunk sites in the open-source C files (`osl_strlen`, etc.) were never registered in `.return_sites`.
- **Fix:** Applied patch `49-validate-open-objects-before-vendor-link.patch` to pass open-source C objects through `objtool` before combining with the vendor binary. Now **227 of 227** return thunk jump sites are correctly cataloged and patched by the kernel at runtime.

### 2. Fix CFG80211 Join & Association Timeouts (`sme.c:845` / Status 16)
- **Root Cause:** When connecting, `wl_bss_connect_done()` reported success before verifying AP presence, passing outdated capability flags that caused BSS lookups to fail and triggered `WARN_ON(bss_not_found)` in `sme.c`. Additionally, stray link-down events during initial join wiped out the SSID profile mid-connection, causing authentication timeouts and status 16 rejections.
- **Fix:** 
  - Gated connection completion with `cfg80211_connect_bss()` to hold valid AP references.
  - Implemented `wl_join_bss()` with single-attempt BSS refresh on join/roam.
  - Prevented premature profile wiping on initial transient link-down events.

### 3. Linux 7.1, 7.2, and 7.4 Forward Compatibility
- Backported Debian `-30` through `-33` fixes:
  - `46-linux71.patch`: cfg80211 `wireless_dev` parameter updates for Linux 7.1+.
  - `47-linux72.patch`: Replaced deprecated kernel `strncpy()` calls with `strscpy()`.
  - `48-linux74.patch`: Adapted key management APIs for Linux 7.4+.

### 4. PCI MSI Interrupt Allocation (BCM4360)
- Preserved and packaged `bcm4360-msi.patch` enabling Message Signaled Interrupts (MSI) for device `14e4:43a0`, falling back to legacy INTx if unavailable.

---

## Repository Contents

- **`patches/`**: Modular, reversible patch series applied on top of pristine Debian/Ubuntu sources:
  - `debian-forward-compat/`: Patches 46, 47, and 48 for future kernel compatibility.
  - `z840/`: Patches 49–56 fixing objtool validation, BSS tracking, RF-kill checks, and join stability.
- **`build.sh`**: Non-root script that compiles and validates the driver out-of-tree against all installed kernel headers.
- **`install.sh`**: DKMS package installer requiring explicit verification and setting up automated fail-safe rollback.
- **`restore-driver.sh`**: Complete offline recovery script capable of restoring the original Ubuntu package and driver modules without internet access.
- **`backup-driver.sh`**: Comprehensive system backup script for driver sources, compiled modules, and network configurations.
- **`test-driver.sh` / `benchmark-driver.sh`**: Passive diagnostics and network benchmark measurement tools.
- **`out/`**: Prebuilt Ubuntu DKMS `.deb` package (`broadcom-sta-dkms_6.30.223.271-29ubuntu1+z840.1_amd64.deb`).

---

## Building from Source

To compile out-of-tree without installing or modifying system files:

```bash
./build.sh
```

To run offline test suites (verifying symbols, return thunks, and event logic):

```bash
python3 test-returns.py
python3 test-events.py
```

---

## License

- Open-source shim layer and patches: ISC / GPL-2.0.
- Proprietary wireless library (`wlc_hybrid.o`): Copyright © Broadcom Corporation (Distributed under terms of Broadcom's binary driver license; see `upstream/lib/LICENSE.txt`).
