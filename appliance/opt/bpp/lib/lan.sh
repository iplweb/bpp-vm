# shellcheck shell=bash
# The machine in the local network (bpp-vm only, not in bpp-wsl): LAN interfaces, the mDNS name from Avahi,
# the Samba share with the backups and its password.
#
# Per-machine identity lives in /var/lib/bpp and is made at the first boot of each copy, never in the image
# (build/provision.sh removes the directory): the share password and the UPnP uuid of bpp-ssdp. (wsdd2 takes
# its uuid from /etc/machine-id, also made at the first boot.)

BPP_VAR="${BPP_VAR:-/var/lib/bpp}"
BPP_BACKUP_DIR="${BPP_BACKUP_DIR:-/srv/bpp-kopie}"
SHARE_USER=bpp
SHARE_NAME=kopie
SHARE_PASSWORD_FILE="$BPP_VAR/kopie-haslo"
# Units that announce the machine in the LAN (`bpp-ctl ogloszenia wylacz` stops and disables them all).
ANNOUNCE_UNITS="avahi-daemon.socket avahi-daemon.service bpp-ssdp.service wsdd2.service"

# lan_ifaces - names of the interfaces with a global IPv4 address, docker bridges and veths left out.
lan_ifaces() {
  ip -4 -o addr show scope global 2>/dev/null | awk '$2 !~ /^(docker|br-|veth)/ { print $2 }' | sort -u
}

# lan_ipv4s - "<IPv4>,..." of those interfaces.
lan_ipv4s() {
  ip -4 -o addr show scope global 2>/dev/null |
    awk '$2 !~ /^(docker|br-|veth)/ { split($4, a, "/"); print a[1] }' | sort -u | paste -sd, -
}

# _avahi <method> - calls org.freedesktop.Avahi.Server.<method> on the system bus, prints the bare value.
_avahi() {
  busctl --timeout=5 call org.freedesktop.Avahi / org.freedesktop.Avahi.Server "$1" 2>/dev/null |
    sed -E 's/^[a-z] //; s/^"(.*)"$/\1/'
}

# mdns_name [wait_s] - the .local name Avahi announces (bpp.local; bpp-2.local when another machine in the LAN
# already has bpp.local). Waits up to wait_s seconds (default 15) for Avahi to finish probing the name.
# Exit codes: 0 - name printed, 1 - Avahi not running (announcements switched off), 2 - Avahi still busy
# (probing, name conflict) after wait_s.
mdns_name() {
  local wait="${1:-15}" i state name
  systemctl is-active --quiet avahi-daemon.service || return 1
  for ((i = 0; i <= wait; i++)); do
    state="$(_avahi GetState)" || state=""
    if [ "$state" = 2 ]; then # AVAHI_SERVER_RUNNING
      name="$(_avahi GetHostNameFqdn | tr '[:upper:]' '[:lower:]')" || name=""
      [[ "$name" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.local$ ]] || return 2
      echo "$name"
      return 0
    fi
    ((i == wait)) || sleep 1
  done
  return 2
}

# share_password_make - a new password that is easy to copy from the console screen: 4 groups of 4 characters
# from 31 (lowercase letters and digits without 0/o, 1/l/i), ~79 bits.
share_password_make() {
  local raw
  # tr | head ends with SIGPIPE for tr: process substitution keeps that out of the exit status
  raw="$(head -c 16 < <(tr -dc 'abcdefghjkmnpqrstuvwxyz23456789' </dev/urandom))"
  [ "${#raw}" -eq 16 ] || return 1
  echo "${raw:0:4}-${raw:4:4}-${raw:8:4}-${raw:12:4}"
}

# share_password - prints the share password (empty output when there is none yet).
share_password() {
  [ -r "$SHARE_PASSWORD_FILE" ] && cat "$SHARE_PASSWORD_FILE"
  return 0
}

# share_setup [new] - the backups directory, the share password (made once, or anew with "new") and the Samba
# user with that password. Run by bpp-boot at every boot: the Samba user is set again each time, so the share
# works also after Samba's password database was lost.
share_setup() {
  local pw
  install -d -m 0755 "$BPP_VAR" || return 1
  if getent group "$SHARE_USER" >/dev/null; then
    install -d -m 2750 -o root -g "$SHARE_USER" "$BPP_BACKUP_DIR" || return 1
  else
    install -d -m 0750 -o root "$BPP_BACKUP_DIR" || return 1
  fi
  if [ "${1:-}" = new ] || [ ! -s "$SHARE_PASSWORD_FILE" ]; then
    pw="$(share_password_make)" || return 1
    (umask 077 && printf '%s\n' "$pw" >"$SHARE_PASSWORD_FILE.tmp") && mv -f "$SHARE_PASSWORD_FILE.tmp" "$SHARE_PASSWORD_FILE" ||
      return 1
  fi
  command -v smbpasswd >/dev/null || return 0
  pw="$(cat "$SHARE_PASSWORD_FILE")"
  printf '%s\n%s\n' "$pw" "$pw" | smbpasswd -s -a "$SHARE_USER" >/dev/null || return 1
}
