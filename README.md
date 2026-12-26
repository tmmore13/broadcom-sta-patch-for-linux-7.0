# BCM4360 / Ubuntu 26.04 Z840 test build

**Experimental, boot-tested on 7.0.0-48-generic.** `out/broadcom-sta-dkms_6.30.223.271-29ubuntu1+z840.1_amd64.deb`
is a local upgrade of Ubuntu's package. Direct dpkg/apt installation bypasses the project
backup gate. Do not install it before a full verified backup and separate owner approval.
No automatic loading, connection changes or kernel replacements are part of the build.

The machine reports an HP Z840 and 14e4:43a0 at 0000:86:00.0, wls5 using wl.
The retail board name is owner-supplied. Both 7.0.0-44 and -48 generic have headers and
DKMS modules. The running ABI at inventory was -48. No other ABI has been tested.

## Reproduce as an ordinary user

Keep this repository local. See `upstream/lib/LICENSE.txt` and `packaging/copyright`.
The Broadcom object must remain intact. The build uses the exact Ubuntu amd64 deb,
verified by its SHA-256 from APT. Set `STOCK_DEB` to its absolute path if it is outside
the original backup. `test-events.py` and the journal scripts default to the original
machine's saved files.

```sh
./build.sh baseline
./build.sh debian
./build.sh
sha256sum -c out/SHA256SUMS
./test-dkms.sh
python3 test-returns.py
python3 test-events.py
./test-driver.sh
```

`baseline` uses the distributed Ubuntu source, `debian` adds patches 46–48,
and the default adds `patches/z840/series` and builds both possible MSI configurations.
The final DKMS test uses temporary directories and an ephemeral test key. No MOK is enrolled.
Logs and modules are under `build/`. The package inherits Ubuntu maintainer scripts,
blacklists and DKMS autoinstall. `BUILD_EXCLUSIVE_KERNEL` limits automatic builds to
7.0.0 generic ABIs; later kernels need validation before widening the match.

Git tags `baseline-deb-29ubuntu1` and `baseline-installed-modified` capture the
distribution-patched amd64 tree and actual installed reference, respectively.
At HEAD `upstream/` is the raw vendor amd64 tree, `i386-pristine/` its companion,
`packaging/` the Ubuntu packaging and `reference-installed-tree/` the local reference.
The build takes the pre-applied Ubuntu source from the verified deb to avoid applying
the 45 distribution patches twice.

See [recovery](RECOVERY.md), [changes](CHANGELOG.md), [analysis](ROOT_CAUSE.md),
[tests](TEST_RESULTS.md), [benchmark](BENCHMARK.md) and [limitations](KNOWN_ISSUES.md).
`install.sh` requires explicit approval and the root snapshot. `uninstall.sh` delegates
to the offline downgrade procedure. Never use a package purge to roll back.
