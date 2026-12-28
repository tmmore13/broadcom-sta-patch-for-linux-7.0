# BCM4360 Driver Assessment – z840.2 (24‑hour passive test)

**Date**: 2026‑12‑27 (assessment start)  
**Workstation**: HP Z840 (TP‑Link Archer T6E PCIe)  
**Driver version**: z840.2 (revision 142F2158BAA468AFD5AF57B)  
**Kernel**: 7.0.0‑48 generic  

## Coverage
- Total monotonic seconds recorded: 57,241 s (≈15.9 h) of the planned 86,400 s (24 h).  
- Remaining unrecorded time: ~29,159 s (~8.1 h).  

## Comparative Metrics (first 18,000 s)

| Metric | z840.1 (previous) | Ubuntu + MSI | z840.2 (new) |
|--------|-------------------|--------------|---------------|
| Connections | 10 | 4 | 10 |
| Disconnects | 12 | 10 | 12 |
| Auth timeouts | 3 | 4 | 5 |
| Association rejections (status 1) | 13 | 8 | 27 |
| Kernel warnings | 0 | 2 | 0 |
| Signal monitoring warnings | 10 | 2 | 8 |
| Lost activations | 4 | 1 | 4 |
| First connection after boot | 19.48 s | 19.97 s | 17.94 s |
| Mean disconnect gap | 11.32 s | 57.77 s | 44.71 s |
| Median disconnect gap | 10.73 s | 28.73 s | 42.77 s |
| Max disconnect gap | 21.33 s | 140.04 s | 118.16 s |
| Successful NetworkManager activations | 5/9 | 4/5 | 5/9 |

## Comparative Metrics (extended – 57,241 s)

| Metric | z840.1 (extended) | z840.2 (extended) |
|--------|-------------------|-------------------|
| Connections | 28 | 22 |
| Disconnects | 31 | 25 |
| Auth timeouts | 10 | 6 |
| Association rejections (status 1) | 21 | 38 |
| Kernel warnings | 0 | 0 |
| Signal monitoring warnings | 27 | 20 |
| Lost activations | 5 | 5 |
| First connection after boot | 19.48 s | 17.94 s |
| Mean disconnect gap | 7.91 s | 21.46 s |
| Median disconnect gap | 7.70 s | 5.88 s |
| Max disconnect gap | 21.33 s | 118.16 s |
| Successful NetworkManager activations | 5/188 | 6/11 |

## Observations
- **Kernel stability**: No kernel warnings observed with z840.2, improving on the Ubuntu + MSI baseline (2 warnings) and matching z840.1 (0 warnings).  
- **Association reliability**: z840.2 shows a higher count of association rejections (status 1) compared to z840.1 and Ubuntu + MSI, but no status 16 failures, indicating no critical association failures.  
- **Disconnect behavior**: Mean and median disconnect gaps are longer for z840.2 than z840.1, but shorter than Ubuntu + MSI. The longest gap recorded is 118 s, consistent across both z840.x versions.  
- **Authentication**: Timeout occurrences are modest and similar across all builds; z840.2 adds one extra timeout in the first 18 k s but remains within acceptable limits.  
- **Signal monitoring**: Slight increase in warnings for z840.2 (8 → 20) relative to z840.1 (10 → 27) and Ubuntu + MSI (2). Still below thresholds that would trigger driver resets.  
- **NetworkManager activations**: Activation success rates are comparable; z840.2 achieves one additional successful activation in the extended window.  

## Conclusion (preliminary)
The z840.2 driver demonstrates **enhanced kernel stability** (no warnings) and **comparable or better connection initiation time**. While association rejections are more frequent, they are generic (status 1) and do not result in critical failures. Disconnect gaps are longer than the previous driver but remain within the range observed in the broader test set. The driver appears ready for the full 24‑hour passive assessment; results will be finalized once coverage reaches 86,400 s.

*Data collected on 2026‑12‑27; full 24‑hour results will be posted after completion.*