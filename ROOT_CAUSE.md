# What the evidence supports

## Failed reassociation on z840.1

The last switch to another AP timed out without a disconnect notification.
In the station completion path, a failed SET_SSID or an incomplete join can
reset the profile while leaving WL_STATUS_CONNECTED set. Linux v7.0
[`__cfg80211_connect_result`](https://github.com/torvalds/linux/blob/v7.0/net/wireless/sme.c#L833)
releases BSS references on timeout but does not clear `wdev->connected`.
`cfg80211_connect` then rejects a fresh attempt without a previous BSSID
with `-EALREADY`. The journal does not capture the actual errno or firmware
events. This is a reproducible mechanism consistent with the observed stall.

Patch 57 consumes the old link flag once, requests disassociation and reports
a local disconnect after the timeout when the prior link was still marked up.
If link-down already consumed that flag, no second disconnect is sent.
Hardware validation is pending. This addresses retry blocking, not the cause
of the initial timeout or intermittent radio losses.

## Connect result at 21:35:37

The Dec 25 kernel capture for 7.0.0-48 includes `__cfg80211_connect_result`
on `cfg80211_event_work`. [Linux v7.0 sme.c:845](https://github.com/torvalds/linux/blob/v7.0/net/wireless/sme.c#L845)
checks `WARN_ON(bss_not_found)`. This matches a success notification for which
cfg80211 cannot resolve the AP. The exact Ubuntu source line was not independently
matched against debug symbols. The asynchronous stack cannot identify the original caller.

In Ubuntu's `wl_cfg80211_hybrid.c`, `wl_bss_connect_done()` ignores the return of
`wl_update_bss_info()` and announces success even if the lookup fails. The fallback
lookup uses two legacy capability constants, effectively selecting PBSS and privacy off
on this kernel. Ubuntu patch 24 fixes only the first lookup. The old code also releases
the BSS before parsing a TIM pointer and discards the resulting DTIM value.

The candidate uses one lookup rule for both attempts, transfers a held reference,
and abandons incomplete joins. It uses the cfg80211 timeout API when no AP status is
available. A failed local lookup can therefore still surface as a timeout. The changes
draw on the open station-event fixes in [patij212 patch 0003](https://github.com/patij212/bcm4360-wl-rx-stall-fix/tree/129cfc6d57d9d92bfa5df9dfbfb56e216f060a01/patches).
No device-identifier logging, vendor binary changes or private IOCTL additions were imported.

The installed edits already guard duplicate disconnects, but clear CONNECTING and
the SSID on link-down during join. The candidate leaves terminal failure to SET_SSID
or cancellation. The tests reproduce code paths, not the sequence emitted by this AP.
The [upstream cfg80211 event ordering change](https://github.com/torvalds/linux/commit/145e565664c7979e21f691ee752ad459af6b12fb)
is a separate possible contributor. Its backport status on this host is unverified.

## Return thunk at 21:04:09

The captured warning occurs during module initialization through `getvar+0x20` and
`wl_module_init`. Both configs enable MITIGATION_RETHUNK and KLP_BUILD. In
`scripts/Makefile.lib`, KLP_BUILD delays objtool; `scripts/Makefile.build`
expects validation at the composite link. Ubuntu patch 42 overrides `objtool-enabled`
for `wl.o` because the legacy vendor object cannot undergo normal validation.
That combination also skips the open code. The compiled `linux_osl.o` has a
`__x86_return_thunk` relocation in `osl_strlen`; the saved stack is consistent with
that return path. This is a build defect with no demonstrated causal link to the
wireless failures 31 minutes later.

Patch 49 uses the kernel's own flags on compiler-built objects. The offset comparison
in `test-returns.py` verifies each thunk relocation against the returned jump site.
The proprietary component remains outside objtool coverage. No boot or CPU policy changes.

## Wireless messages

* Status 16 denotes authentication timeout. The Ubuntu glue itself maps
  `WLC_E_STATUS_NO_NETWORKS` to `WLAN_STATUS_AUTH_TIMEOUT`; a supplicant rejection
  alone cannot establish a bad password or an AP-issued status frame.
* On the candidate boot, `wls5` had a status-1 rejection at 17.934 s followed by
  connection at 19.476 s. The candidate uses `cfg80211_connect_timeout()` on
  several failure paths. [Linux 7.0 nl80211](https://github.com/torvalds/linux/blob/v7.0/net/wireless/nl80211.c)
  maps negative connect status to `WLAN_STATUS_UNSPECIFIED_FAILURE` (1) plus
  a timeout attribute. We cannot infer which path caused this event. Comparing
  status 16 alone can overstate improvement when failure reporting changes.
* Local reason 3 indicates a locally generated departure, including user requests
  or NetworkManager cleanup. Reason 0 can be the driver discarding the device reason.
  Neither provides a count of uncommanded RF losses.
* Signal monitoring requires optional CQM support missing from the driver's ops.
  The candidate exposes a current RSSI sample through `get_station` but neither
  `set_cqm_rssi_config` nor `set_cqm_rssi_range_config`. The unscoped warning
  occurred at 19.476 s, the same instant as connection. Implementing a dummy
  success callback would falsely advertise threshold notifications.
  `send_event_marker` failure concerns an nl80211 diagnostic marker. Its errno text
  does not establish a routing failure. Static addressing, DNS and profiles are unchanged.

## Source selection

See [the revision and patch table](research/debian-series/patch-series.md) and
[changelogs](research/debian-series/changelogs.md). [Salsa](https://salsa.debian.org/broadcom-sta-team/broadcom-sta)
and the [Debian tracker](https://tracker.debian.org/pkg/broadcom-sta) showed -33.
The [Ubuntu release](https://launchpad.net/ubuntu/+source/broadcom-sta/6.30.223.271-29ubuntu1)
already has the 6.5 fix. -32 and -33 provide no identified runtime fix for 7.0.
The [mojzis fork](https://github.com/mojzis/broadcom-sta-patched) mainly repeats
kbuild, timer and 6.17 radio callback adaptations. Historical Arch changes overlap
the Ubuntu series. Gentoo r12 applies joanbm's mainline series, also represented in
recent Debian patches. [RPM Fusion](https://github.com/rpmfusion/wl-kmod) 026
addresses different empty bodies; 027 and [Packman](https://pmbs.links2linux.de/public/source/Essentials/broadcom-wl)
advertise scan IE capacity. Advertising unsupported IE handling was rejected.
These external comparisons are selective; only the Debian delta was evaluated as a full series.
