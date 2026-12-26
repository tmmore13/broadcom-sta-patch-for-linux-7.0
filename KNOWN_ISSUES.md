# Remaining risks

* Installation is blocked pending a full root snapshot and explicit approval.
  The latest unprivileged check intentionally returns 20. The partial snapshot cannot
  preserve root-only credentials or initramfs. Package maintainer scripts can replace
  the on-disk modules and regenerate boot artifacts. A test signature is not a trusted MOK.
* Only Ubuntu amd64 7.0.0-44/-48 generic were built. Newer DKMS matches need testing.
  The build relies on internal kbuild variables. The inherited combined-object exception
  remains; the vendor object has no modern compiler instrumentation. Do not relax IBT,
  Secure Boot or CPU mitigations to load this driver.
* Firmware might omit a terminal SET_SSID event or reorder events between attempts.
  Cancellation, late success, scan completion, roaming failure, power state and teardown
  races still need hardware testing. A missing roam BSS can leave the previous userspace
  association until a subsequent event. The changes are not a complete concurrency audit.
* The installed tree forced `mpc=0`, `roam_off=1` and `bcn_timeout=20` twice.
  The candidate follows Ubuntu defaults; this changes the comparison against the
  live -48 driver. The existing MSI override is honored. Measure policy and IRQ effects
  separately before attributing performance differences to the join patches.
* No new WPA3/SAE, firmware, CQM or regulatory capability is claimed. AP-side logs
  and controlled tests are needed to distinguish RF, AP, credentials and driver failures.
  CPU, power and throughput tuning is deferred until stability is established.
