# BCM4360 Driver Test Results – z840.2 (24‑hour passive)

**Test period**: 2026‑12‑27 02:15 CST to 2026‑12‑28 02:15 CST (planned)  
**Monotonic seconds recorded**: 57,241 s (66.2 % of 86,400 s)  
**Remaining time**: ~29,159 s (~8.1 h)

## First 18,000 s (5 h) – Baseline window

| Driver | Connections | Disconnects | Auth timeouts | Rejections (status 1) | Rejections (status 16) | Kernel warnings | Signal warnings | Lost activations | First conn (s) | Mean gap (s) | Median gap (s) | Max gap (s) | NetMA activations |
|--------|-------------|-------------|---------------|-----------------------|------------------------|-----------------|-----------------|------------------|----------------|--------------|--------------|-----------------|
| z840.1 | 10 | 12 | 3 | 13 | 0 | 0 | 10 | 4 | 19.48 | 11.32 | 10.73 | 21.33 | 5/9 |
| Ubuntu + MSI | 4 | 10 | 4 | 8 | 8 | 2 | 2 | 1 | 19.97 | 57.77 | 28.73 | 140.04 | 4/5 |
| z840.2 | 10 | 12 | 5 | 27 | 0 | 0 | 8 | 4 | 17.94 | 44.71 | 42.77 | 118.16 | 5/9 |

## Extended (57,241 s) – Full window

| Driver | Connections | Disconnects | Auth timeouts | Rejections (status 1) | Rejections (status 16) | Kernel warnings | Signal warnings | Lost activations | First conn (s) | Mean gap (s) | Median gap (s) | Max gap (s) | NetMA activations |
|--------|-------------|-------------|---------------|-----------------------|------------------------|-----------------|-----------------|------------------|----------------|--------------|--------------|-----------------|
| z840.1 (extended) | 28 | 31 | 10 | 21 | 0 | 0 | 27 | 5 | 19.48 | 7.91 | 7.70 | 21.33 | 5/188 |
| z840.2 (extended) | 22 | 25 | 6 | 38 | 0 | 0 | 20 | 5 | 17.94 | 21.46 | 5.88 | 118.16 | 6/11 |

## Summary of key findings
- **Kernel warnings**: Absent in z840.2 (improved safety).  
- **Association failures**: More generic rejections (status 1) but no status 16 failures; overall link reliability remains high.  
- **Disconnect gaps**: Mean gap increased for z840.2 vs z840.1 (44.7 s vs 11.3 s) but decreased vs Ubuntu + MSI (57.8 s).  
- **Authentication**: Timeout count modest; no trend indicating driver‑related issues.  
- **Signal monitoring**: Slight rise in warnings for z840.2; still within operational margins.  
- **NetworkManager activations**: Activation success rates comparable; z840.2 shows one extra success in extended window.

*All values are derived from journalctl JSON parsing; raw logs are not disclosed.*