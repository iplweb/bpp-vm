#!/usr/bin/env bash
# Hyper-V disk: build/make-vhdx.sh <version>
# In:  dist/bpp-vm-<version>.qcow2 (build-image.sh)
# Out: dist/bpp-vm-<version>-hyperv.zip with bpp-vm-<version>.vhdx (dynamic) - Hyper-V has no appliance
#      format to import, the user creates a VM around this disk.
# OPTIONAL, NOT RELEASED: only the OVA is published; on Windows users get bpp-wsl instead. The Hyper-V steps
# (Generation 2, 4 GB static memory, the Secure Boot template below) were in the README up to commit 1693008.
# Works as Generation 1 (BIOS) and Generation 2 (UEFI; Secure Boot with the "Microsoft UEFI Certificate
# Authority" template - Debian boots through the shim signed by it).
set -euo pipefail

if [[ $# -ne 1 || -z "$1" ]]; then
  echo "Użycie: $0 <wersja>" >&2
  exit 2
fi
version="$1"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$repo/dist/bpp-vm-$version.qcow2"
out="$repo/dist/bpp-vm-$version-hyperv.zip"
[ -f "$src" ] || { echo "Brak $src - najpierw build/build-image.sh" >&2; exit 1; }

work="$(mktemp -d "$repo/dist/vhdx.XXXXXX")"
trap 'rm -rf "$work"' EXIT
vhdx="bpp-vm-$version.vhdx"
qemu-img convert -O vhdx -o subformat=dynamic "$src" "$work/$vhdx"
rm -f "$out.part"
(cd "$work" && zip -q -1 "$out.part" "$vhdx")
mv -f "$out.part" "$out"
ls -l "$out" >&2
echo "$out"
