#!/bin/bash
set -euo pipefail
source "$(dirname "$(realpath "$0")")/verify-backup.sh"
[[ $# == 0 ]] || fail 'usage: backup-driver.sh (user: partial; sudo: full)'
[[ $(installed "$pkg") == "installed $stock" ]] || fail 'expected installed Ubuntu baseline'
prereqs
if (( EUID == 0 )); then
    [[ ${SUDO_USER:-} == timothy && ${SUDO_UID:-} == "$(id -u timothy)" ]] || fail 'full backup requires sudo from timothy'
    [[ -d $private ]] || mkdir -m700 "$private"
    [[ ! -L $private && $(stat -c %u:%a "$private") == 0:700 ]] || fail 'unsafe root directory'
    snap=$(mktemp -d "$private/full.$(date -u +%Y%m%dT%H%M%SZ).XXXXXXXX")
else
    base=${BACKUP_ROOT:-$HOME/broadcom-driver-backup}
    mkdir -p -- "$base"
    snap=$(mktemp -d "$(realpath "$base")/partial.$(date -u +%Y%m%dT%H%M%SZ).XXXXXXXX")
fi
echo "Snapshot: $snap"
cd "$snap"
# Canonical metadata for a reproducible hash of the exact local tree and MSI override.
tar --sort=name --mtime=@0 --owner=0 --group=0 -cf driver.tar -C / "$src" "$override" "$blacklist"
dpkg-query -W -f='${Package}\t${Version}\t${Status}\t${Depends}\n' "$pkg" "${deps[@]}" > deps.txt
# Keep the installed userspace build tools independently of the APT cache.
# Select package-owned /usr files only, excluding headers archived in state.tar.
dpkg-query -L "${deps[@]}" | python3 -c '
import os,sys
for path in sorted(set(sys.stdin.read().splitlines())):
    if path.startswith("/usr/") and not path.startswith("/usr/src/") and (
            os.path.isfile(path) or os.path.islink(path)):
        sys.stdout.buffer.write(os.fsencode(path[1:])+b"\0")
' | tar -C / --no-recursion --null -T - -cf tools.tar
for k in "${kernels[@]}"; do
    cp -- "$(module "$k")" "$k.ko.zst"
    cmp -s "$k.ko.zst" "/$dkmsdir/$k/x86_64/module/wl.ko.zst" || fail "DKMS mismatch $k"
done
apt_hash=$(apt-cache show "$pkg=$stock" | awk '$1=="SHA256:"{print $2}')
[[ $apt_hash == "$apt_sha" ]] || fail 'APT hash unavailable or inconsistent'
for candidate in "/var/cache/apt/archives/$deb" "/home/timothy/broadcom-driver-backup/20261226T041905Z/pristine-packages/$deb" "$here/research/community/baseline/$deb"; do
    if [[ -f $candidate && ! -L $candidate ]]; then cat "$candidate" > "$deb"; break; fi
done
[[ -s $deb ]] || fail 'place the Ubuntu amd64 deb in research/community/baseline/'
printf '%s  %s\n' "$apt_hash" "$deb" | sha256sum --quiet -c -
if (( EUID == 0 )); then
    [[ ! -f /etc/default/grub ]] || state+=(etc/default/grub)
    tar --acls --xattrs -C / -cf state.tar "${state[@]}" 2>/dev/null || fail 'system archive incomplete'
    cp "$here"/{backup-driver,verify-backup,restore-driver}.sh "$here/RECOVERY.md" .
    chmod 600 ./*.sh RECOVERY.md
    nmcli -g GENERAL.STATE device show wls5 >/dev/null
    nmcli -g ipv4.method connection show 'Einsteinspalace PCIe static' | grep -qx manual || fail 'expected static IPv4 profile'
    nmcli -g connection.uuid connection show 'Einsteinspalace PCIe static' > profile.uuid
    chmod 600 profile.uuid
    files+=(state.tar profile.uuid backup-driver.sh verify-backup.sh restore-driver.sh RECOVERY.md)
fi
sha256sum "${files[@]}" > SHA256SUMS
"$here/verify-backup.sh" "$snap" || {
    rc=$?
    if (( EUID != 0 && rc == 20 )); then exit 0; fi
    exit "$rc"
}
