#!/bin/bash
# Deliberately require a verified root snapshot before staging an upgrade.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
source ./verify-backup.sh
[[ $# == 2 && $1 == --install-with-one-fallback-reboot && $EUID == 0 ]] || fail 'requires approval, root and --install-with-one-fallback-reboot FULL_SNAPSHOT'
"$here/check-boot-module.sh" "$2"
snap=$(realpath -e "$2")
receipt=$private/trial-${snap##*/}
[[ ! -e $receipt ]] || fail 'a trial already exists for this snapshot'
[[ $(installed "$pkg") == "installed $stock" ]] || fail 'wrong installed version'
[[ $(uname -r) == "${kernels[0]}" || $(uname -r) == "${kernels[1]}" ]] || fail 'untested kernel'
[[ $(dkms status -m broadcom-sta -v "$ver") == "$(printf "broadcom-sta/$ver, %s, x86_64: installed\n" "${kernels[@]}")" ]] || fail 'unexpected DKMS inventory'
tar --sort=name --mtime=@0 --owner=0 --group=0 -cf - -C / "$src" "$override" "$blacklist" | cmp - "$2/driver.tar"
for k in "${kernels[@]}"; do
    cmp "$(module "$k")" "$2/$k.ko.zst"
    tar -xOf "$snap/state.tar" "boot/initrd.img-$k" | cmp - "/boot/initrd.img-$k"
done
candidate=out/${pkg}_${experiment}_amd64.deb
sha256sum "$candidate" | cmp - out/SHA256SUMS
[[ $(dpkg-deb -f "$candidate" Version) == "$experiment" && $(dpkg-deb -f "$candidate" Package) == "$pkg" ]] || fail 'wrong package'
unit=wl-z840-guard.service
[[ ! -e /etc/systemd/system/$unit && ! -L /etc/systemd/system/$unit ]] || fail 'existing guard; inspect it first'
[[ $snap =~ ^/root/broadcom-driver-backup/full\.[a-zA-Z0-9.]+$ ]] || fail 'bad snapshot path'
systemctl is-enabled --quiet xrdp
systemctl is-enabled --quiet NetworkManager
python3 rdp-guard.py check
mkdir -m700 "$receipt"
install -m700 restore-driver.sh verify-backup.sh rdp-guard.py "$receipt/"
install -m600 RECOVERY.md "$receipt/"
install -m600 "$candidate" "$receipt/candidate.deb"
printf '%s  %s\n' ac615eb579108465e28726514b13ce90e2f43bf45fca97c55bdfb32cb73d7b54 "$receipt/candidate.deb" | sha256sum -c -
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
    [[ $(modinfo -k "$k" -F srcversion wl) == "$(modinfo -F srcversion "build/z840/$k/msi/wl.ko")" ]] || fail "unexpected module $k"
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
