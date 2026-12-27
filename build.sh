#!/usr/bin/env bash
# No DKMS registration. Use isolated, space-free trees for each ABI.
set -euo pipefail
export LC_ALL=C
umask 022
cd "$(dirname "$(realpath "$0")")"
[[ $EUID != 0 ]] || { echo 'Build as an ordinary user.' >&2; exit 1; }
variant=${1:-z840}
case $variant in baseline|debian|z840) ;; *) exit 2;; esac
v=6.30.223.271
version=$v-29ubuntu1+z840.2
stock=${STOCK_DEB:-$HOME/broadcom-driver-backup/20261226T041905Z/pristine-packages/broadcom-sta-dkms_${v}-29ubuntu1_amd64.deb}
echo "5a9ca3537df630eed1cfd99cf46e04ec8b18b165c86d8103c503857c13378794  $stock" | sha256sum -c -
t=$(mktemp -d /tmp/wl.XXXXXXXX)
trap 'rm -rf -- "$t"' EXIT
out=$PWD/build/$variant
if [[ $variant == z840 ]]; then out=$PWD/build/z840.2; fi
mkdir -p "$out" out/z840.2
root=$t/pkg
src=$root/usr/src/broadcom-sta-$v
dpkg-deb -R "$stock" "$root"
apply() {
  local p
  while read -r p; do
    patch --batch --forward --fuzz=0 --no-backup-if-mismatch -s -p2 -d "$src" < "$1/$p"
  done < "$1/series"
}
if [[ $variant != baseline ]]; then apply patches/debian-forward-compat; fi
if [[ $variant == z840 ]]; then
  apply patches/z840
  # This machine's /etc/dkms override requests the local patch on every build.
  install -Dm644 reference-installed-tree/patches/bcm4360-msi.patch "$src/patches/bcm4360-msi.patch"
  # Enter kbuild directly: DKMS passes KERNELRELEASE before the outer
  # vendor makefile has read auto.conf, yielding a false cfg80211 warning.
  sed -i '/^MAKE\[0\]=/d' "$src/dkms.conf"
  cat >> "$src/dkms.conf" <<'DKMS'
MAKE[0]="make -C ${kernel_source_dir} M=${dkms_tree}/${PACKAGE_NAME}/${PACKAGE_VERSION}/build CC=x86_64-linux-gnu-gcc modules"
DKMS
  printf '\nBUILD_EXCLUSIVE_KERNEL="^7[.]0[.]0-[0-9]+-generic$"\n' >> "$src/dkms.conf"
fi
cmp "$src/lib/wlc_hybrid.o_amd64" upstream/lib/wlc_hybrid.o_shipped
for k in 7.0.0-{44,48}-generic; do
  h=/lib/modules/$k/build
  [[ -s $h/Module.symvers ]] || { echo "Missing headers: $k"; exit 1; }
  for mode in standard $([[ $variant == z840 ]] && echo msi); do
    b=$out/$k/$mode
    mkdir -p "$b"
    m=$t/$k-$mode
    cp -a "$src" "$m"
    if [[ $mode == msi ]]; then patch -d "$m" -p1 -F0 -s < "$m/patches/bcm4360-msi.patch"; fi
    make -C "$m" -j4 V=1 CC=x86_64-linux-gnu-gcc KVER="$k" > "$b/compile.log" 2>&1 || { tail -15 "$b/compile.log" | cut -c1-220; exit 1; }
    grep -iE 'warning:|error:|: warning|: error' "$b/compile.log" > "$b/warnings.txt" || :
    cat "$b/warnings.txt" | cut -c1-180
    ko=$m/wl.ko
    [[ $(modinfo -F name "$ko") == wl && $(modinfo -F vermagic "$ko") == "$k "* ]]
    nm -u "$ko" | awk '{print $2}' | sort > "$b/imports"
    awk '{print $2}' "$h/Module.symvers" | sort -u > "$t/exports"
    comm -23 "$b/imports" "$t/exports" > "$b/unresolved"
    [[ ! -s $b/unresolved ]] || { cat "$b/unresolved"; exit 1; }
    readelf -SW "$ko" > "$b/sections"
    if [[ $variant == z840 ]]; then grep -q '\.return_sites ' "$b/sections"; fi
    cp "$ko" "$b/wl.ko"
    echo "PASS $k $mode $(modinfo -F srcversion "$ko")"
  done
done
[[ $variant == z840 ]] || exit 0
sed -i "s/^Version: .*/Version: $version/; /^Installed-Size:/d; s/^Description: /Description: EXPERIMENTAL Z840 - /" "$root/DEBIAN/control"
install -m644 upstream/lib/LICENSE.txt "$root/usr/share/doc/broadcom-sta-dkms/LICENSE.Broadcom"
(cd "$root" && find usr -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum > DEBIAN/md5sums)
package=out/z840.2/broadcom-sta-dkms_${version}_amd64.deb
dpkg-deb --root-owner-group -b "$root" "$package"
sha256sum "$package" > out/z840.2/SHA256SUMS
