#!/usr/bin/env bash
# Packs the master image into an OVA: build/make-ova.sh <version>
# In:  dist/bpp-vm-<version>.qcow2 (build-image.sh)
# Out: dist/bpp-vm-<version>.ova = tar of bpp-vm.ovf (descriptor), bpp-vm.mf (SHA-256 manifest) and
#      bpp-vm-disk1.vmdk (streamOptimized). Imports in VirtualBox, VMware Workstation/Player/ESXi and Proxmox.
#
# Hardware in the descriptor is deliberately the common denominator of those hypervisors: BIOS, LSI Logic
# SCSI disk, Intel E1000 NIC (Debian drives all of them, every hypervisor emulates them), "Bridged" network,
# so the machine gets an address in the LAN and BPP is reachable at https://<that address>/ with no setup.
set -euo pipefail

if [[ $# -ne 1 || -z "$1" ]]; then
  echo "Użycie: $0 <wersja>" >&2
  exit 2
fi
version="$1"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$repo/dist/bpp-vm-$version.qcow2"
out="$repo/dist/bpp-vm-$version.ova"
[ -f "$src" ] || { echo "Brak $src - najpierw build/build-image.sh" >&2; exit 1; }

CPUS="${BPP_VM_CPUS:-2}"
MEMORY_MB="${BPP_VM_MEMORY_MB:-4096}"
tag="$(cat "$repo/dist/bpp-vm-$version.image-tag")"

work="$(mktemp -d "$repo/dist/ova.XXXXXX")"
trap 'rm -rf "$work"' EXIT

disk="bpp-vm-disk1.vmdk"
qemu-img convert -O vmdk -o subformat=streamOptimized "$src" "$work/$disk"
capacity="$(qemu-img info --output=json "$src" | jq -r '."virtual-size"')"
disk_size="$(stat -c %s "$work/$disk")"

sed -e "s|@VERSION@|$version|g" -e "s|@IMAGE_TAG@|$tag|g" \
  -e "s|@DISK_FILE@|$disk|g" -e "s|@DISK_FILE_SIZE@|$disk_size|g" -e "s|@DISK_CAPACITY@|$capacity|g" \
  -e "s|@CPUS@|$CPUS|g" -e "s|@MEMORY_MB@|$MEMORY_MB|g" \
  "$repo/build/bpp-vm.ovf.in" >"$work/bpp-vm.ovf"
if grep -q '@[A-Z_]*@' "$work/bpp-vm.ovf"; then
  echo "Niepodstawione pola w bpp-vm.ovf" >&2
  exit 1
fi
if command -v xmllint >/dev/null; then xmllint --noout "$work/bpp-vm.ovf"; fi

(cd "$work" && for f in bpp-vm.ovf "$disk"; do
  printf 'SHA256(%s)= %s\n' "$f" "$(sha256sum "$f" | cut -d' ' -f1)"
done) >"$work/bpp-vm.mf"

# OVF 1.0: plain ustar, descriptor first, manifest next, then the disk.
tar --format=ustar --owner=0 --group=0 --numeric-owner -C "$work" -cf "$out.part" bpp-vm.ovf bpp-vm.mf "$disk"
mv -f "$out.part" "$out"
ls -l "$out" >&2
echo "$out"
