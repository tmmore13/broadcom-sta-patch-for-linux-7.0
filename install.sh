#!/bin/bash
# Deliberately require a verified root snapshot before staging an upgrade.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
source ./verify-backup.sh
[[ $# == 2 && $1 == --approved-install && $EUID == 0 ]] || fail 'requires approval, root and --approved-install FULL_SNAPSHOT'
"$here/check-boot-module.sh" "$2"
[[ $(installed "$pkg") == "installed $stock" ]] || fail 'wrong installed version'
[[ $(uname -r) == "${kernels[0]}" || $(uname -r) == "${kernels[1]}" ]] || fail 'untested kernel'
[[ $(dkms status -m broadcom-sta -v "$ver") == "$(printf "broadcom-sta/$ver, %s, x86_64: installed\n" "${kernels[@]}")" ]] || fail 'unexpected DKMS inventory'
tar --sort=name --mtime=@0 --owner=0 --group=0 -cf - -C / "$src" "$override" "$blacklist" | cmp - "$2/driver.tar"
for k in "${kernels[@]}"; do
    cmp "$(module "$k")" "$2/$k.ko.zst"
done
candidate=out/${pkg}_${experiment}_amd64.deb
sha256sum "$candidate" | cmp - out/SHA256SUMS
[[ $(dpkg-deb -f "$candidate" Version) == "$experiment" && $(dpkg-deb -f "$candidate" Package) == "$pkg" ]] || fail 'wrong package'
umask 022
dpkg --install "$candidate"
for k in "${kernels[@]}"; do
    check_module "$(module "$k")" "$k"
    [[ $(modinfo -k "$k" -F srcversion wl) == "$(modinfo -F srcversion "build/z840/$k/msi/wl.ko")" ]] || fail "unexpected module $k"
done
echo 'Package installed on disk. No module reload or reboot requested.'
