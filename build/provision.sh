#!/usr/bin/env bash
# Runs INSIDE the build VM (Debian 13 generic cloud image), started by cloud-init from the CIDATA disc
# (see build-image.sh). Turns the stock image into the BPP appliance:
#   Docker CE, the BPP stack in /opt/bpp with its images pulled, bpp.service, systemd-networkd DHCP on any
#   wired NIC, user bpp, guest tools for the common hypervisors, announcements in the LAN (Avahi/mDNS,
#   bpp-ssdp, wsdd2), Samba with the backups share and the daily backup timer; then removes cloud-init and
#   everything machine-specific (machine-id, SSH host keys, Samba's SID, /var/lib/bpp, logs) so every
#   imported copy starts as a new machine.
# Secrets (database password, SECRET_KEY, CA, share password, UPnP/WSD uuids) are NOT made here: bpp-boot
# makes them at the first boot of each copy. The last line on the serial console is BPP-PROVISION-OK or BPP-PROVISION-FAILED.
set -Eeuo pipefail
trap 'echo "BPP-PROVISION-FAILED (line $LINENO)"' ERR

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DEBIAN_FRONTEND=noninteractive TERM=dumb
# plain line-by-line output for the serial log (no progress bars)
echo 'APT::Color "0"; Dpkg::Progress-Fancy "0"; quiet "1";' >/etc/apt/apt.conf.d/99bpp-build
step() { printf '\n=== %s ===\n' "$*"; }

step "Pakiety systemowe"
apt-get update
apt-get -y -o Dpkg::Options::=--force-confold full-upgrade
apt-get install -y --no-install-recommends \
  ca-certificates curl jq openssl util-linux iproute2 sudo less nano \
  cloud-guest-utils e2fsprogs systemd-resolved console-setup \
  open-vm-tools qemu-guest-agent hyperv-daemons \
  python3 avahi-daemon avahi-utils libnss-mdns samba wsdd2 bzip2

step "VirtualBox Guest Additions (VBoxService)"
# Only the user-space part of the current Guest Additions (VBoxService: time sync, the guest's IP address
# and OS for VirtualBox's manager, shutdown requests; VBoxControl; mount.vboxsf). The kernel modules are
# the ones built into Debian's kernel (vboxguest, vboxsf), so nothing is compiled and kernel updates
# cannot break them. On other hypervisors the service does not start (ConditionVirtualization=oracle).
vbox_base=https://download.virtualbox.org/virtualbox
vbox_ver="$(curl -fsSL "$vbox_base/LATEST-STABLE.TXT")"
[[ "$vbox_ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Nieprawidłowa wersja VirtualBoxa: $vbox_ver" >&2; exit 1; }
ga_iso="VBoxGuestAdditions_$vbox_ver.iso"
ga_tmp="$(mktemp -d)"
curl -fsSL "$vbox_base/$vbox_ver/SHA256SUMS" -o "$ga_tmp/SHA256SUMS"
curl -fsSL "$vbox_base/$vbox_ver/$ga_iso" -o "$ga_tmp/$ga_iso"
(cd "$ga_tmp" && grep -F "*$ga_iso" SHA256SUMS | sed 's/ \*/  /' | sha256sum -c -)
mkdir "$ga_tmp/iso" "$ga_tmp/run" "$ga_tmp/files"
mount -o loop,ro "$ga_tmp/$ga_iso" "$ga_tmp/iso"
# --nox11: makeself would otherwise try to open a terminal window
sh "$ga_tmp/iso/VBoxLinuxAdditions.run" --nox11 --noexec --target "$ga_tmp/run" >/dev/null 2>&1
umount "$ga_tmp/iso"
tar -xjf "$ga_tmp/run/VBoxGuestAdditions-amd64.tar.bz2" -C "$ga_tmp/files" sbin/VBoxService bin/VBoxControl other/mount.vboxsf LICENSE
install -m 0755 "$ga_tmp/files/sbin/VBoxService" /usr/sbin/VBoxService
install -m 0755 "$ga_tmp/files/bin/VBoxControl" /usr/bin/VBoxControl
install -m 0755 "$ga_tmp/files/other/mount.vboxsf" /usr/sbin/mount.vboxsf
install -D -m 0644 "$ga_tmp/files/LICENSE" /usr/share/doc/virtualbox-guest-additions/LICENSE
echo "$vbox_ver" >/usr/share/doc/virtualbox-guest-additions/VERSION
echo "BPP-GUEST-ADDITIONS $vbox_ver"
rm -rf "$ga_tmp"
cat >/etc/systemd/system/vboxservice.service <<'UNIT'
[Unit]
Description=VirtualBox Guest Additions (VBoxService)
ConditionVirtualization=oracle
After=systemd-modules-load.service

[Service]
ExecStartPre=/sbin/modprobe vboxguest
ExecStart=/usr/sbin/VBoxService --foreground
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
systemctl enable vboxservice.service

step "Docker CE"
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
. /etc/os-release
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian ${VERSION_CODENAME} stable" \
  >/etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y --no-install-recommends docker-ce docker-ce-cli containerd.io docker-compose-plugin
# container logs rotated, so a test machine left running for months does not fill its disk
mkdir -p /etc/docker
cat >/etc/docker/daemon.json <<'JSON'
{ "log-driver": "local", "log-opts": { "max-size": "20m", "max-file": "3" } }
JSON
systemctl enable docker
systemctl restart docker

step "Stos BPP"
cp -a "$SRC/appliance/." /
# everything copied belongs to root and is not writable by group/others (the build checkout's umask may be 002)
(cd "$SRC/appliance" && find . -mindepth 1 -printf '/%P\0') | xargs -0 chown -h root:root
(cd "$SRC/appliance" && find . -mindepth 1 ! -type l -printf '/%P\0') | xargs -0 chmod go-w
chmod 0755 /opt/bpp/bin/*
chmod a+r /opt/bpp/lib/*.sh
chmod 0440 /etc/sudoers.d/bpp
install -m 0644 "$SRC/image-tag" /opt/bpp/image-tag
install -m 0644 "$SRC/version" /opt/bpp/version
ln -sfn /opt/bpp/bin/bpp-ctl /usr/local/bin/bpp-ctl
systemctl enable bpp.service bpp-ssdp.service bpp-backup.timer bpp-refresh.timer

step "Sieć lokalna: mDNS (bpp.local), SSDP, WS-Discovery, Samba (udział z kopiami zapasowymi)"
# Avahi: IPv4 only; allow-interfaces (the LAN interfaces, not docker bridges) is written by bpp-boot
sed -i -E 's/^#?[[:space:]]*use-ipv6=.*/use-ipv6=no/; s/^#?[[:space:]]*publish-aaaa-on-ipv4=.*/publish-aaaa-on-ipv4=no/;
  s/^#?[[:space:]]*allow-interfaces=.*/#allow-interfaces=/' /etc/avahi/avahi-daemon.conf
grep -qx 'use-ipv6=no' /etc/avahi/avahi-daemon.conf
# until bpp-boot writes the LAN interfaces, Samba listens on loopback only
printf 'interfaces = lo\nbind interfaces only = yes\n' >/etc/samba/bpp-interfaces.conf
testparm -s /etc/samba/smb.conf >/dev/null
# no NetBIOS (smb.conf: disable netbios) and no AD domain controller
for unit in nmbd.service samba-ad-dc.service; do
  if systemctl list-unit-files "$unit" >/dev/null 2>&1; then
    systemctl disable --now "$unit"
    systemctl mask "$unit"
  fi
done
systemctl enable avahi-daemon.service smbd.service wsdd2.service
echo "zapora: $(nft list ruleset 2>/dev/null | grep -c . || true) linii reguł nftables"

step "Obrazy BPP"
tag="$(tr -d '[:space:]' </opt/bpp/image-tag)"
mapfile -t images < <(sed -nE 's/^[[:space:]]*image:[[:space:]]*(.*[^[:space:]])[[:space:]]*$/\1/p' /opt/bpp/docker-compose.yml |
  sed -E "s/\\$\\{BPP_IMAGE_TAG[^}]*\\}/$tag/" | awk '!seen[$0]++')
for image in "${images[@]}"; do
  echo "docker pull $image"
  docker pull --quiet --platform linux/amd64 "$image"
done
docker image ls
systemctl stop docker docker.socket

step "Użytkownik bpp"
id bpp >/dev/null 2>&1 || useradd --create-home --shell /bin/bash --groups sudo,adm bpp
echo 'bpp:bpp' | chpasswd
chage -d 0 bpp # the password has to be changed at the first login
passwd -l root
# the cloud image's default user, if cloud-init made one
if id debian >/dev/null 2>&1; then userdel -r debian; fi

step "Sieć: systemd-networkd + resolved, DHCP na każdym interfejsie przewodowym"
rm -f /etc/netplan/*.yaml /etc/systemd/network/10-netplan-* /etc/systemd/network/*cloud-init* \
  /etc/network/interfaces.d/50-cloud-init*
systemctl enable systemd-networkd systemd-resolved
hostnamectl set-hostname bpp 2>/dev/null || echo bpp >/etc/hostname
sed -i -E '/^127\.0\.1\.1[[:space:]]/d' /etc/hosts
echo '127.0.1.1 bpp' >>/etc/hosts

step "SSH wyłączony (włączenie: sudo systemctl enable --now ssh)"
if systemctl list-unit-files ssh.service >/dev/null 2>&1; then
  systemctl disable ssh.service ssh.socket 2>/dev/null || true # ssh.socket does not exist on every release
fi

step "GRUB i konsola"
if [ -f /etc/default/grub ]; then
  sed -i -E 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=1/' /etc/default/grub
  # tty0 last = the primary console: boot messages on the hypervisor's screen, still a copy on ttyS0
  # quiet + loglevel=3: container network messages (veth, bridge) must not scroll the status screen away
  # video=1024x768: a fixed console size on every hypervisor (VirtualBox's VMSVGA would pick 1280x800,
  # VMware 1024x768...) - with the 12x24 font below that is 85x32 characters, enough for the 80x25 status screen
  sed -i -E 's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="console=ttyS0,115200 console=tty0 video=1024x768 quiet loglevel=3"/' /etc/default/grub
  # the same mode for GRUB and for the firmware framebuffer used before the DRM driver loads
  grep -q '^GRUB_GFXMODE=' /etc/default/grub || echo 'GRUB_GFXMODE=1024x768' >>/etc/default/grub
  grep -q '^GRUB_GFXPAYLOAD_LINUX=' /etc/default/grub || echo 'GRUB_GFXPAYLOAD_LINUX=keep' >>/etc/default/grub
  update-grub
fi
# Console font: Terminus 12x24 (8x16 was too small to read) with Polish letters AND the half blocks (U+2580,
# U+2584) of the logo on the status screen - the "Vietnamese" set of console-setup has both (Lat2 and Uni2
# lack the half blocks)
sed -i -E 's/^CODESET=.*/CODESET="Vietnamese"/; s/^FONTFACE=.*/FONTFACE="Terminus"/; s/^FONTSIZE=.*/FONTSIZE="12x24"/' \
  /etc/default/console-setup
echo 'kernel.printk = 3 4 1 3' >/etc/sysctl.d/20-bpp-quiet-console.conf
# tty1 shows only the current status: clear the screen before each login prompt (Debian's default keeps it)
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat >/etc/systemd/system/getty@tty1.service.d/bpp-clear.conf <<'GETTY'
[Service]
ExecStart=
ExecStart=-/sbin/agetty -o '-- \\u' - ${TERM}
TTYVTDisallocate=yes
GETTY
rm -f /etc/motd
cat >/etc/motd <<'MOTD'

  BPP - maszyna wirtualna do TESTÓW. Polecenia (jako root lub przez sudo):
    sudo bpp-ctl compose ps          stan usług
    sudo bpp-ctl compose logs -f appserver
    sudo bpp-ctl demo lem            dane demo (realistyczny | lem | wiedzmin)
    sudo bpp-ctl diag | less         raport diagnostyczny
    sudo bpp-ctl backup              kopia zapasowa teraz (codziennie o 02:30 sama)
    sudo bpp-ctl kopie-haslo         hasło do udziału \\bpp.local\kopie
    sudo systemctl restart bpp       ponowne uruchomienie BPP

MOTD

step "Usunięcie cloud-init i sprzątanie"
mapfile -t gone < <(dpkg-query -W -f '${db:Status-Status} ${Package}\n' cloud-init netplan.io ifupdown 2>/dev/null |
  awk '$1 == "installed" { print $2 }')
[ "${#gone[@]}" -eq 0 ] || apt-get purge -y "${gone[@]}"
apt-get autoremove -y --purge
apt-get clean
rm -rf /var/lib/apt/lists/* /var/lib/cloud /etc/cloud /etc/apt/apt.conf.d/99bpp-build
rm -f /etc/ssh/ssh_host_*
# Samba makes its machine SID (secrets.tdb) and the user database when smbd first starts - each copy its own
# one by one: stopped together, the socket's stop cancels the service's job
for unit in wsdd2.service smbd.service avahi-daemon.socket avahi-daemon.service; do systemctl stop "$unit"; done
find /var/lib/samba /var/cache/samba -type f \( -name '*.tdb' -o -name '*.ldb' \) -delete
rm -rf /var/lib/bpp /var/log/samba/*
: >/etc/machine-id
rm -f /var/lib/dbus/machine-id /var/lib/systemd/random-seed
rm -f /etc/issue.d/50-bpp.issue
journalctl --rotate
journalctl --vacuum-time=1s
find /var/log -type f \( -name '*.log' -o -name '*.gz' -o -name '*.[0-9]' \) -delete
rm -rf /tmp/* /var/tmp/* /root/.bash_history

# After the cleanup, so the list matches the packages that stay in the image. Docker is needed only to read
# the images (bpp-licencje creates containers without starting them and removes them).
step "Dołączone oprogramowanie i licencje (/opt/bpp/share/licencje, http://<adres>/licencje-vm/)"
install -m 0644 "$SRC/LICENSE" /opt/bpp/LICENSE
systemctl start docker
/opt/bpp/bin/bpp-licencje /opt/bpp/share/licencje
systemctl stop docker docker.socket
rm -rf /tmp/* /var/tmp/*

step "Zwolnienie pustego miejsca na dysku"
sync
fstrim -av

echo "BPP-PROVISION-OK"
