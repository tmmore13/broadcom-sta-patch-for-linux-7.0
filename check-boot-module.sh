#!/bin/bash
# Compare the saved boot image with the live system. Never load a module.
set -euo pipefail
source "$(dirname "$(realpath "$0")")/verify-backup.sh"
[[ $# == 1 && $EUID == 0 ]] || fail 'usage: sudo ./check-boot-module.sh FULL_SNAPSHOT'
snap=$(realpath -e -- "$1")
verify "$snap"
k=$(uname -r)
[[ $k == 7.0.0-48-generic ]] || fail 'expected the original -48 boot'
loaded=$(cat /sys/module/wl/srcversion)
disk=$(modinfo -k "$k" -F srcversion wl)
cmp -s "$(module "$k")" "$snap/$k.ko.zst" || fail 'disk module changed'
echo "Loaded srcversion=$loaded; disk srcversion=$disk"
tmp=$(mktemp -d /root/wl-check.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
image=$tmp/image
tar -xOf "$snap/state.tar" "boot/initrd.img-$k" > "$image"
cmp -s "$image" "/boot/initrd.img-$k" || fail 'initramfs changed since snapshot'
3cpio --list "$image" > "$tmp/list"
mapfile -t entries < <(grep -E '^([.]/)?(usr/)?lib/modules/[^/]+/(.*/)?wl[.]ko([.](zst|xz|gz))?$' "$tmp/list")
[[ ${#entries[@]} == 1 ]] || fail "expected a single wl in initramfs, found ${#entries[@]}"
ko=$tmp/${entries[0]##*/}
3cpio --extract --to-stdout "$image" -- "${entries[0]}" > "$ko"
[[ $(modinfo -F name "$ko") == wl && $(modinfo -F vermagic "$ko") == "$k "* ]] || fail 'wrong boot module ABI'
boot=$(modinfo -F srcversion "$ko")
echo "Saved initramfs srcversion=$boot"
[[ -n $boot && $boot == "$loaded" ]] || fail 'boot module does not match running source identifier'
echo 'Boot module source ID matches loaded wl. No installation or reload performed.'
