#!/bin/bash
# Rehearse source recovery unprivileged, without registering or installing.
set -euo pipefail
source "$(dirname "$(realpath "$0")")/verify-backup.sh"
[[ $# == 1 && $EUID != 0 ]] || fail 'use a partial snapshot as an ordinary user'
snap=$(realpath -e "$1")
rc=0
"$here/verify-backup.sh" "$snap" || rc=$?
[[ $rc == 20 ]] || fail 'expected partial verification'
t=$(mktemp -d /tmp/sta-restore.XXXXXXXX)
trap 'rm -rf -- "$t"' EXIT
tar -xf "$snap/driver.tar" -C "$t"
for k in "${kernels[@]}"; do
    if [[ $k == 7.0.0-44-generic ]]; then
        dpkg-deb -x "$snap/$deb" "$t/stock"
        cp -a "$t/stock/$src" "$t/$k"
    else
        cp -a "$t/$src" "$t/$k"
        patch --batch -F0 -s -p1 -d "$t/$k" < "$t/$src/patches/bcm4360-msi.patch"
    fi
    make -C "$t/$k" CC=x86_64-linux-gnu-gcc KVER="$k" -j4 > "$t/log" 2>&1 || { tail "$t/log"; exit 1; }
    [[ $(modinfo -F vermagic "$t/$k/wl.ko") == "$k "* ]]
    echo "$k: rebuild $(modinfo -F srcversion "$t/$k/wl.ko"); saved $(modinfo -F srcversion "$snap/$k.ko.zst")"
    [[ $(modinfo -F srcversion "$t/$k/wl.ko") == "$(modinfo -F srcversion "$snap/$k.ko.zst")" ]]
done
