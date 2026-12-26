#!/bin/bash
# Shared checks for this Z840 only. Never source data from a snapshot.
set -euo pipefail
umask 077
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset TAR_OPTIONS CDPATH
here=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
pkg=broadcom-sta-dkms
ver=6.30.223.271
stock=$ver-29ubuntu1
experiment=$stock+z840.1
deb=${pkg}_${stock}_amd64.deb
# apt-cache show broadcom-sta-dkms=6.30.223.271-29ubuntu1 (Ubuntu amd64)
apt_sha=5a9ca3537df630eed1cfd99cf46e04ec8b18b165c86d8103c503857c13378794
source_sha=f9c5406568886fab7a3d139ce664c71fb6a30905abeca68437cee72b54ee1bd7
kernels=(7.0.0-44-generic 7.0.0-48-generic)
module_sha=(c3e8d84be61f5631cf3c5d8d73f48166627705e443658a2ab5712830d94a8e05 c0d800259e828160d0811fbbe03ca7742c62350101c85212a892283fef91147d)
src=usr/src/broadcom-sta-$ver
override=etc/dkms/broadcom-sta-$ver.conf
blacklist=etc/modprobe.d/$pkg.conf
dkmsdir=var/lib/dkms/broadcom-sta/$ver
private=/root/broadcom-driver-backup
files=(driver.tar "$deb" deps.txt tools.tar)
deps=(dkms build-essential gcc gcc-15 gcc-15-x86-64-linux-gnu cpp-15-x86-64-linux-gnu libgcc-15-dev make binutils binutils-x86-64-linux-gnu perl patch zstd kmod libssl-dev dracut)
state=(var/lib/dkms/broadcom-sta etc/dkms etc/modprobe.d etc/netplan etc/NetworkManager run/NetworkManager/system-connections)
state+=("$src" boot/grub/grub.cfg etc/default/grub.d etc/grub.d)
for k in "${kernels[@]}"; do
    files+=("$k.ko.zst")
    deps+=("linux-headers-${k%-generic}" "linux-headers-$k")
    state+=("usr/src/linux-headers-${k%-generic}" "usr/src/linux-headers-$k" "boot/initrd.img-$k")
    state+=("lib/modules/$k/updates/dkms/wl.ko.zst" "boot/config-$k")
done
fail() { echo "STOP: $*" >&2; exit 1; }
installed() { dpkg-query -W -f='${db:Status-Status} ${Version}' "$1"; }
module() { echo "/lib/modules/$1/updates/dkms/wl.ko.zst"; }
check_module() {
    zstd -qt "$1"
    [[ $(modinfo -F name "$1") == wl && $(modinfo -F vermagic "$1") == "$2 "* ]] || fail "invalid wl for $2"
}
prereqs() {
    local p k b
    for p in dkms make gcc-15 patch zstd modinfo depmod dracut dpkg-deb; do command -v "$p" >/dev/null || fail "missing $p"; done
    for p in "${deps[@]}"; do [[ $(installed "$p") == 'installed '* ]] || fail "missing installed package $p"; done
    for k in "${kernels[@]}"; do
        b=/lib/modules/$k/build
        [[ $(realpath -e "$b") == /usr/src/linux-headers-"$k" && -s $b/Makefile && -s $b/Module.symvers && -x $b/scripts/mod/modpost ]] || fail "headers $k"
    done
}
check_state() {
    # Inspect only; never extract credentials or print profile names.
    python3 - "${kernels[@]}" <<'PY'
import sys, tarfile
with tarfile.open('state.tar','r:') as t:
    names = {m.name for m in t if m.isfile() and m.size}
    required = {'etc/NetworkManager/NetworkManager.conf', 'etc/dkms/framework.conf',
                'etc/dkms/broadcom-sta-6.30.223.271.conf', 'etc/modprobe.d/broadcom-sta-dkms.conf'}
    for k in sys.argv[1:]:
        required.update([f'boot/initrd.img-{k}', f'usr/src/linux-headers-{k}/Makefile',
                         f'usr/src/linux-headers-{k[:-8]}/Makefile', f'usr/src/linux-headers-{k}/Module.symvers',
                         f'var/lib/dkms/broadcom-sta/6.30.223.271/{k}/x86_64/module/wl.ko.zst'])
    if not required <= names or not t.getmember('etc/NetworkManager/system-connections').isdir():
        sys.exit('Incomplete system archive')
    uuid = open('profile.uuid').read().strip()
    if len(uuid) != 36 or 'boot/grub/grub.cfg' not in names:
        sys.exit('Missing boot configuration or profile ID')
    for prefix, suffix in [('etc/netplan/', '.yaml'), ('run/NetworkManager/system-connections/', '.nmconnection')]:
        if not any(n.startswith(prefix) and uuid in n and n.endswith(suffix) for n in names):
            sys.exit('Missing network configuration')
PY
}
verify() (
    local snap mode i k f
    snap=$(realpath -e -- "$1")
    mode=partial
    if (( EUID == 0 )); then
        [[ $snap == "$private"/full.* && ${snap%/*} == "$private" && $(stat -c %u:%a "$private") == 0:700 && ! -L $private ]] || fail 'expected private full snapshot'
        mode=full
        files+=(state.tar profile.uuid backup-driver.sh verify-backup.sh restore-driver.sh RECOVERY.md)
    fi
    cd -- "$snap"
    [[ $(stat -c %u:%a .) == "$EUID:700" ]] || fail 'unsafe snapshot directory'
    for f in "${files[@]}" SHA256SUMS; do
        [[ -f $f && ! -L $f && -s $f && $(stat -c %u:%a:%h "$f") == "$EUID:600:1" ]] || fail "missing or unsafe $f"
    done
    sha256sum "${files[@]}" | cmp -s - SHA256SUMS || fail 'checksum manifest mismatch'
    printf '%s  %s\n' "$apt_sha" "$deb" "$source_sha" driver.tar | sha256sum --quiet -c -
    [[ $(dpkg-deb -f "$deb" Package) == "$pkg" && $(dpkg-deb -f "$deb" Version) == "$stock" && $(dpkg-deb -f "$deb" Architecture) == amd64 ]] || fail 'wrong deb'
    tar -tf driver.tar "$override" "$blacklist" "$src/patches/bcm4360-msi.patch" "$src/dkms.conf" >/dev/null
    prereqs
    tar -tf tools.tar usr/sbin/dkms usr/bin/make usr/bin/x86_64-linux-gnu-gcc-15 >/dev/null
    for i in 0 1; do
        k=${kernels[i]}
        printf '%s  %s\n' "${module_sha[i]}" "$k.ko.zst" | sha256sum --quiet -c -
        check_module "$k.ko.zst" "$k"
        echo "OK: saved wl SHA256 and vermagic $k"
    done
    if [[ $mode == partial ]]; then
        echo 'PARTIAL_INTEGRITY=yes BACKUP_VERIFIED=no OFFLINE_RECOVERY_READY=no'
        exit 20
    fi
    check_state
    echo 'BACKUP_VERIFIED=yes OFFLINE_RECOVERY_READY=yes'
)
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    [[ $# == 1 ]] || fail 'usage: verify-backup.sh SNAPSHOT'
    verify "$1"
fi
