#!/bin/bash
# Use local paths even for the ephemeral test signing key. No key enrollment.
set -euo pipefail
[[ $EUID != 0 ]] || exit 1
cd "$(dirname "$(realpath "$0")")"
sha256sum -c out/z840.2/SHA256SUMS
t=$(mktemp -d /tmp/wl-test.XXXXXXXX)
trap 'rm -rf -- "$t"' EXIT
mkdir -p "$t/dkms" "$t/modules"
export mok_signing_key="$t/test.key" mok_certificate="$t/test.der"
dpkg-deb -R out/z840.2/broadcom-sta-dkms_6.30.223.271-29ubuntu1+z840.2_amd64.deb "$t/pkg"
(cd "$t/pkg" && md5sum --quiet -c DEBIAN/md5sums)
opts=(--dkmstree "$t/dkms" --sourcetree "$t/pkg/usr/src" --installtree "$t/modules" -m broadcom-sta -v 6.30.223.271)
dkms add "${opts[@]}"
for k in 7.0.0-{44,48}-generic; do
    dkms build "${opts[@]}" -k "$k" --kernelsourcedir "/lib/modules/$k/build" -j 4
    tree=$t/dkms/broadcom-sta/6.30.223.271/$k/x86_64
    ko=$(find "$tree/module" -name 'wl.ko*' -type f)
    [[ $(modinfo -F vermagic "$ko") == "$k "* ]]
    cp "$tree/log/make.log" "build/z840.2/$k/dkms.log"
    echo "DKMS PASS $k $(modinfo -F srcversion "$ko")"
done
