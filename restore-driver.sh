#!/bin/bash
set -euo pipefail
source "$(dirname "$(realpath "$0")")/verify-backup.sh"
[[ $# == 3 && $1 == --snapshot && ( $3 == --dry-run || $3 == --apply-z840-rollback ) ]] || fail 'usage: restore-driver.sh --snapshot DIR (--dry-run | --apply-z840-rollback)'
snap=$(realpath -e -- "$2")
receipt=$private/trial-${snap##*/}
if [[ $(installed "$pkg") == "installed $stock+z840.2" ]]; then
    experiment=$stock+z840.2
    receipt+=.z840.2
fi
if [[ $3 == --dry-run ]]; then
    echo "DRY RUN: only $pkg $experiment -> $stock"
    echo 'Save current files; unpack Ubuntu deb; restore local source, blacklist and MSI override before configure.'
    echo "Rebuild DKMS for ${kernels[*]}; reinstate original binaries and exact boot images. No reload."
    if [[ $(installed "$pkg") != "installed $experiment" ]]; then echo 'Apply blocked: exact experiment is not installed.'; fi
else
    (( EUID == 0 )) || fail 'root required to apply'
fi
verify "$snap"
[[ $(installed "$pkg") == "installed $experiment" ]] || fail 'exact experiment required'
[[ -d $receipt && ! -L $receipt && $(stat -c %u:%a "$receipt") == 0:700 ]] || fail 'missing trusted install receipt'
sha256sum /boot/initrd.img-7.0.0-{44,48}-generic | cmp - "$receipt/boot.sha256" || fail 'boot images changed since installation; review before rollback'
[[ $(dpkg --print-architecture) == amd64 && -d /$src && ! -L /$src ]] || fail 'unexpected host or source'
[[ $(realpath -e "/$dkmsdir/source") == "/$src" ]] || fail 'unexpected DKMS tree'
# The package prerm removes all instances of this exact DKMS identity.
expected=$(printf "broadcom-sta/$ver, %s, x86_64: installed\n" "${kernels[@]}")
actual=$(dkms status -m broadcom-sta -v "$ver")
[[ $actual == "$expected" ]] || fail 'unexpected DKMS inventory'
current=("$src" var/lib/dkms/broadcom-sta etc/dkms "$blacklist")
for k in "${kernels[@]}"; do
    live=$(module "$k")
    check_module "$live" "$k"
    current+=("${live#/}" "boot/initrd.img-$k")
done
if [[ $3 == --dry-run ]]; then echo 'Preflight passed. No changes.'; exit 0; fi

work=$(mktemp -d "$private/before.XXXXXXXX")
echo "Pre-restore files: $work"
cd "$work"
tar -C / -cf before.tar "${current[@]}" 2>/dev/null || fail 'cannot save pre-restore files'
sha256sum before.tar > SHA256SUMS
tar -xf "$snap/driver.tar"
tar --acls --xattrs -xf "$snap/state.tar" "$src" boot/initrd.img-7.0.0-{44,48}-generic
[[ $(installed "$pkg") == "installed $experiment" ]] || fail 'package changed'
trap 'echo "Rollback interrupted. Keep wl loaded; inspect pre-restore files before reboot." >&2' ERR
umask 022
# prerm unregisters the shared DKMS name; postinst must see the edited source.
dpkg --unpack "$snap/$deb"
mv -T "/$src" unpacked-source
cp -a "$src" "/$src"
install -m644 "$override" "/$override"
install -m644 "$blacklist" "/$blacklist"
dpkg --configure "$pkg"
[[ $(installed "$pkg") == "installed $stock" ]]
diff -qr "$src" "/$src"
for k in "${kernels[@]}"; do
    dkms build -m broadcom-sta -v "$ver" -k "$k" --force
    dkms install -m broadcom-sta -v "$ver" -k "$k" --force
    check_module "$(module "$k")" "$k"
done
# The historical builds differ. Keep DKMS and modprobe in sync with each exact signed binary.
for k in "${kernels[@]}"; do
    for dest in "/$dkmsdir/$k/x86_64/module/wl.ko.zst" "$(module "$k")"; do
        install -m644 "$snap/$k.ko.zst" "$dest"
        cmp -s "$snap/$k.ko.zst" "$dest"
    done
    depmod -a "$k"
    cmp -s "$snap/$k.ko.zst" "$(modinfo -k "$k" -n wl)"
    # Package triggers may regenerate the image with the wrong historical wl.
    # Publish the saved image atomically on the same filesystem.
    stage=$(mktemp -d /boot/.wl-restore.XXXXXXXX)
    cp -a "boot/initrd.img-$k" "$stage/image"
    cmp "boot/initrd.img-$k" "$stage/image"
    mv -T "$stage/image" "/boot/initrd.img-$k"
    rmdir "$stage"
    cmp "boot/initrd.img-$k" "/boot/initrd.img-$k"
done
[[ $(dkms status -m broadcom-sta -v "$ver") == "$expected" ]]
echo 'Restored on disk. Running module unchanged.'
