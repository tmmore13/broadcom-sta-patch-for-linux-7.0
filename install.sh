#!/bin/bash
# Deliberately require a verified root snapshot before staging an upgrade.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
source ./verify-backup.sh
[[ $# == 2 && $1 == --install-with-one-fallback-reboot && $EUID == 0 ]] || fail 'requires approval, root and --install-with-one-fallback-reboot FULL_SNAPSHOT'
snap=$(realpath -e "$2")
verify "$snap"
old=$private/trial-${snap##*/}
receipt=$old.z840.2
[[ ! -e $receipt ]] || fail 'a trial already exists for this snapshot'
[[ $(installed "$pkg") == "installed $experiment" ]] || fail 'expected z840.1'
[[ $(uname -r) == "${kernels[1]}" && $(cat /sys/module/wl/srcversion) == 84AE1E32380296728D0351A ]] || fail 'unexpected live driver'
[[ -d $old && ! -L $old && $(stat -c %u:%a "$old") == 0:700 && -f $old/accepted && ! -e $old/armed ]] || fail 'expected accepted first trial'
"$old/restore-driver.sh" --snapshot "$snap" --dry-run
experiment=$stock+z840.2
[[ $(dkms status -m broadcom-sta -v "$ver") == "$(printf "broadcom-sta/$ver, %s, x86_64: installed\n" "${kernels[@]}")" ]] || fail 'unexpected DKMS inventory'
for f in "$override" "$blacklist"; do tar -xOf "$snap/driver.tar" "$f" | cmp - "/$f"; done
printf '%s  %s\n' ac615eb579108465e28726514b13ce90e2f43bf45fca97c55bdfb32cb73d7b54 "$old/candidate.deb" | sha256sum -c -
tmp=$(mktemp -d "$private/check.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
dpkg-deb -x "$old/candidate.deb" "$tmp"
diff -qr "$tmp/$src" "/$src"
for k in "${kernels[@]}"; do
    [[ $(modinfo -k "$k" -F srcversion wl) == 84AE1E32380296728D0351A ]] || fail "unexpected old wl $k"
done
candidate=out/z840.2/${pkg}_${experiment}_amd64.deb
sha256sum "$candidate" | cmp - out/z840.2/SHA256SUMS
[[ $(dpkg-deb -f "$candidate" Version) == "$experiment" && $(dpkg-deb -f "$candidate" Package) == "$pkg" ]] || fail 'wrong package'
unit=wl-z840-2-guard.service
[[ $(systemctl is-enabled wl-z840-guard.service || :) == disabled && $(systemctl is-active wl-z840-guard.service || :) == inactive ]] || fail 'prior guard not retired'
[[ ! -e /etc/systemd/system/$unit && ! -L /etc/systemd/system/$unit ]] || fail 'existing guard; inspect it first'
[[ $snap =~ ^/root/broadcom-driver-backup/full\.[a-zA-Z0-9.]+$ ]] || fail 'bad snapshot path'
systemctl is-enabled --quiet xrdp
systemctl is-enabled --quiet NetworkManager
python3 rdp-guard.py check
mkdir -m700 "$receipt"
install -m700 restore-driver.sh verify-backup.sh rdp-guard.py "$receipt/"
install -m600 RECOVERY.md "$receipt/"
install -m600 "$candidate" "$receipt/candidate.deb"
printf '%s  %s\n' b2834d254c77adcfe25335c0c4e22a9d6c4958ed5246b7431aabf2b8f3c50865 "$receipt/candidate.deb" | sha256sum -c -
tar -C / -cf "$receipt/before.tar" "$src" var/lib/dkms/broadcom-sta etc/dkms "$blacklist" boot/initrd.img-7.0.0-{44,48}-generic "lib/modules/${kernels[0]}/updates/dkms/wl.ko.zst" "lib/modules/${kernels[1]}/updates/dkms/wl.ko.zst"
sha256sum "$receipt/before.tar" > "$receipt/before.sha256"
sha256sum -c "$receipt/before.sha256"
echo "Offline recovery scripts: $receipt"
printf '%s\n' "$snap" > "$receipt/snapshot"
cat /proc/sys/kernel/random/boot_id > "$receipt/install-boot"
cat > "$receipt/$unit" <<EOF
[Unit]
Description=One-trial Broadcom STA remote access rollback
After=local-fs.target
RequiresMountsFor=$receipt /boot /var/lib/dpkg
ConditionPathExists=$receipt/armed
StartLimitIntervalSec=0

[Service]
Type=simple
ExecStart=/usr/bin/python3 -I $receipt/rdp-guard.py watch
Restart=on-failure
RestartSec=10
UMask=0077

[Install]
WantedBy=multi-user.target
EOF
install -m644 "$receipt/$unit" "/etc/systemd/system/$unit"
systemctl daemon-reload
systemctl enable "$unit"
systemctl is-enabled --quiet "$unit"
touch "$receipt/armed"
sync -f "$receipt"
umask 022
trap 'echo "Installation interrupted. Do not reboot. Check the package and guard receipt." >&2' ERR
dpkg --install "$receipt/candidate.deb"
for k in "${kernels[@]}"; do
    update-initramfs -u -k "$k"
done
sha256sum /boot/initrd.img-7.0.0-{44,48}-generic > "$receipt/boot.sha256"
for k in "${kernels[@]}"; do
    check_module "$(module "$k")" "$k"
    [[ $(modinfo -k "$k" -F srcversion wl) == 142F2158BAA468AFD5AF57B ]] || fail "unexpected module $k"
    image=/boot/initrd.img-$k
    3cpio --list "$image" > "$receipt/$k.list"
    mapfile -t entries < <(grep -E '(^|/)wl[.]ko([.](zst|xz|gz))?$' "$receipt/$k.list")
    if [[ ${#entries[@]} == 0 && $k == 7.0.0-44-generic ]]; then continue; fi
    [[ ${#entries[@]} == 1 ]] || fail "check initramfs manually for $k before reboot"
    embedded=$receipt/${entries[0]##*/}
    3cpio --extract --to-stdout "$image" -- "${entries[0]}" > "$embedded"
    [[ $(modinfo -F vermagic "$embedded") == "$k "* && $(modinfo -F srcversion "$embedded") == "$(modinfo -k "$k" -F srcversion wl)" ]] || fail "initramfs mismatch $k; do not reboot"
done
"$receipt/restore-driver.sh" --snapshot "$snap" --dry-run
touch "$receipt/ready"
sync -f "$receipt"
echo 'Guard armed for next boot. Package installed on disk. No module reload or reboot requested.'
