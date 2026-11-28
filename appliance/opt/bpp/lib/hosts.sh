# shellcheck shell=bash
# Obsluga listy hostow (CSV): localhost, adresy IPv4 i nazwy mDNS (<nazwa>.local, nadaje je Avahi).

# BPP answers on 443 (bridged network: https://<IP>/) and on 8443 (the same nginx; with NAT the host
# forwards its port 8443 to it, so the browser shows https://localhost:8443/). CSRF has to accept both origins.
BPP_HTTPS_PORTS="443 8443"

_hosts_is_ipv4() {
  local ip="$1" octet
  local -a parts
  [[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
  IFS=. read -ra parts <<<"$ip"
  for octet in "${parts[@]}"; do
    ((10#$octet <= 255)) || return 1
  done
}

# _hosts_is_mdns <name> -> 0 for a single-label mDNS name such as bpp.local or bpp-2.local (what Avahi
# announces; on a name conflict in the LAN it appends -2, -3, ...).
_hosts_is_mdns() {
  [[ "$1" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.local$ ]]
}

# hosts_validate <csv> -> 0 gdy kazdy element to localhost, IPv4 albo nazwa .local.
hosts_validate() {
  local csv="$1" h
  local -a items
  [ -n "$csv" ] || return 1
  [[ "$csv" != *$'\n'* ]] || return 1
  # Caly lancuch naraz: brak pustych elementow, przecinkow na brzegach i podwojnych.
  [[ "$csv" =~ ^[a-z0-9.-]+(,[a-z0-9.-]+)*$ ]] || return 1
  IFS=, read -ra items <<<"$csv"
  for h in "${items[@]}"; do
    [ "$h" = localhost ] || _hosts_is_ipv4 "$h" || _hosts_is_mdns "$h" || return 1
  done
}

# hosts_render_env <csv> -> zawartosc hosts.env na stdout.
hosts_render_env() {
  local csv="$1" h origins=""
  local -a items
  hosts_validate "$csv" || return 1
  IFS=, read -ra items <<<"$csv"
  local port
  for h in "${items[@]}"; do
    for port in $BPP_HTTPS_PORTS; do
      if [ "$port" = 443 ]; then
        origins+="${origins:+,}https://${h}"
      else
        origins+="${origins:+,}https://${h}:${port}"
      fi
    done
  done
  if [ "$csv" = localhost ]; then
    echo "DJANGO_BPP_HOSTNAME=localhost"
  else
    echo "DJANGO_BPP_HOSTNAMES=$csv"
  fi
  echo "DJANGO_BPP_CSRF_EXTRA_ORIGINS=$origins"
}
