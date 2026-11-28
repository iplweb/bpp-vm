#!/usr/bin/env bash
# Builds the BPP appliance disk: build/build-image.sh <BPP_IMAGE_TAG> <version>
# Result: dist/bpp-vm-<version>.qcow2 - the master image every other format is converted from (make-ova.sh, ...).
#
# How: the Debian 13 "generic" cloud image (BIOS + UEFI, full kernel - needed for VirtualBox/VMware/Hyper-V
# hardware) is booted once under QEMU/KVM with no display. cloud-init finds the CIDATA disc made here, which
# carries the appliance files and provision.sh; provision.sh sets everything up and the VM powers off.
# Needs: qemu-system-x86_64 with /dev/kvm, qemu-img, genisoimage (or xorriso), curl, sha512sum.
set -euo pipefail

if [[ $# -ne 2 || -z "$1" || -z "$2" ]]; then
  echo "Użycie: $0 <BPP_IMAGE_TAG> <wersja>" >&2
  exit 2
fi
tag="$1"
version="$2"
[[ "$tag" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "Nieprawidłowy tag obrazów: $tag" >&2; exit 2; }
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.]+)?$ ]] || { echo "Nieprawidłowa wersja: $version" >&2; exit 2; }

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEBIAN_IMAGE_URL="${DEBIAN_IMAGE_URL:-https://cloud.debian.org/images/cloud/trixie/latest}"
DEBIAN_IMAGE="debian-13-generic-amd64.qcow2"
DISK_SIZE="${BPP_VM_DISK_SIZE:-40G}"
BUILD_TIMEOUT="${BPP_VM_BUILD_TIMEOUT:-3600}"

cache="$repo/cache"
work="$repo/dist/work"
out="$repo/dist/bpp-vm-$version.qcow2"
mkdir -p "$cache" "$work" "$repo/dist"
rm -rf "${work:?}"/*

# 1. Base image, checked against Debian's SHA512SUMS (always fetched fresh: "latest" moves).
curl -fsSL "$DEBIAN_IMAGE_URL/SHA512SUMS" -o "$work/SHA512SUMS"
want="$(awk -v f="$DEBIAN_IMAGE" '$2 == f { print $1 }' "$work/SHA512SUMS")"
[ -n "$want" ] || { echo "Brak $DEBIAN_IMAGE w SHA512SUMS" >&2; exit 1; }
if [ ! -f "$cache/$DEBIAN_IMAGE" ] || [ "$(sha512sum "$cache/$DEBIAN_IMAGE" | cut -d' ' -f1)" != "$want" ]; then
  echo "Pobieranie $DEBIAN_IMAGE..." >&2
  curl -fSL --progress-bar "$DEBIAN_IMAGE_URL/$DEBIAN_IMAGE" -o "$cache/$DEBIAN_IMAGE.part"
  [ "$(sha512sum "$cache/$DEBIAN_IMAGE.part" | cut -d' ' -f1)" = "$want" ] ||
    { echo "Suma SHA-512 $DEBIAN_IMAGE się nie zgadza" >&2; exit 1; }
  mv -f "$cache/$DEBIAN_IMAGE.part" "$cache/$DEBIAN_IMAGE"
fi

# 2. Working disk: a full copy (not an overlay - the result must stand alone), grown to the target size;
#    cloud-init's growpart extends the root partition at the build boot.
qemu-img convert -O qcow2 "$cache/$DEBIAN_IMAGE" "$work/disk.qcow2"
qemu-img resize "$work/disk.qcow2" "$DISK_SIZE"

# 3. CIDATA disc: cloud-init NoCloud seed + the payload for provision.sh.
seed="$work/seed"
mkdir -p "$seed/bpp"
cp -a "$repo/appliance" "$seed/bpp/appliance"
cp "$repo/build/provision.sh" "$seed/bpp/provision.sh"
cp "$repo/LICENSE" "$seed/bpp/LICENSE"
echo "$tag" >"$seed/bpp/image-tag"
echo "$version" >"$seed/bpp/version"
printf 'instance-id: bpp-vm-build\nlocal-hostname: bpp\n' >"$seed/meta-data"
cat >"$seed/user-data" <<'USERDATA'
#cloud-config
users: []
disable_root: true
ssh_pwauth: false
growpart:
  mode: auto
  devices: ["/"]
runcmd:
  - - bash
    - -c
    - |
      mkdir -p /mnt/cidata
      mount -o ro "$(blkid -L cidata || blkid -L CIDATA)" /mnt/cidata
      cp -a /mnt/cidata/bpp /root/bpp-provision
      umount /mnt/cidata
      if bash /root/bpp-provision/provision.sh >/dev/ttyS1 2>&1; then :; else echo "BPP-PROVISION-FAILED" >/dev/ttyS1; fi
      rm -rf /root/bpp-provision
      sync
      poweroff
USERDATA
if command -v genisoimage >/dev/null; then
  genisoimage -quiet -output "$work/seed.iso" -volid cidata -joliet -rock "$seed"
else
  xorriso -as mkisofs -quiet -output "$work/seed.iso" -volid cidata -joliet -rock "$seed"
fi

# 4. Provisioning boot; the VM powers itself off at the end. Two serial ports: ttyS0 = kernel console (and a
#    login getty, which hangs up the line when it starts - nothing else may write there), ttyS1 = output of
#    provision.sh only.
console_log="$work/console.log"
log="$work/provision.log"
echo "Provisioning w QEMU (log: $log, konsola: $console_log)..." >&2
timeout "$BUILD_TIMEOUT" qemu-system-x86_64 \
  -machine q35,accel=kvm -cpu host -smp 4 -m 4096 \
  -display none -serial "file:$console_log" -serial "file:$log" -monitor none \
  -drive "file=$work/disk.qcow2,if=virtio,format=qcow2,discard=unmap,detect-zeroes=unmap" \
  -cdrom "$work/seed.iso" \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
  -no-reboot
tail -n 30 "$log" >&2
grep -q 'BPP-PROVISION-OK' "$log" || { echo "Provisioning nie powiódł się - pełny log: $log (konsola: $console_log)" >&2; exit 1; }

# 5. Compact: rewriting skips the clusters fstrim freed.
qemu-img convert -O qcow2 -c "$work/disk.qcow2" "$out.part"
mv -f "$out.part" "$out"
echo "$tag" >"${out%.qcow2}.image-tag"
qemu-img info "$out" >&2
echo "$out"
