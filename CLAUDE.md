# CLAUDE.md

Language: README.md, PRIVACY.md and every message the user sees (console screen, `bpp-ctl` output) are
Polish; code comments, commit messages and this file are English.

The stack in `appliance/opt/bpp` is derived from `iplweb/bpp-wsl` (`distro/rootfs/opt/bpp`). Differences:
ports 443/8443/80 instead of 8443 only, CSRF origins for both ports (`lib/hosts.sh`), the CA certificate
served on port 80, `bpp-ctl demo`, the hint in `nginx/starting.html` (VM console instead of the tray icon), and `bin/bpp-boot` (run by `bpp.service`) instead of the Windows tray
app. Also VM-only: `.local` (mDNS) names in the host list (`lib/hosts.sh`, `lib/cert.sh` - the CA's name
constraints permit `.local`), `lib/lan.sh` (LAN interfaces, Avahi name, Samba share password),
`bin/bpp-ssdp` (UPnP announcement), `bin/bpp-licencje` (included software and licences, made at build
time, served at /licencje-vm/) with the footer link nginx adds to BPP's pages (`sub_filter` - this distribution
only, BPP itself must stay unchanged), and the `bpp-ctl` commands `backup`, `restore`, `kopie-haslo`,
`ogloszenia` (`backup`/`restore` would suit bpp-wsl too). When fixing something in the shared parts (`bpp-ctl`, `lib/`, `docker-compose.yml`, `nginx/`,
`dbserver/`), check whether bpp-wsl needs the same fix.

The image must never contain secrets or per-machine identity: `bpp-ctl init` (database password,
SECRET_KEY, local CA) runs at the first boot of each copy, `bpp-boot` makes the share password and the
UPnP uuid (`/var/lib/bpp`; wsdd2 uses machine-id), and `build/provision.sh` empties machine-id and deletes SSH host
keys, Samba's tdb files (machine SID) and `/var/lib/bpp`. Keep it that way.

The console screen (`bpp-boot` `issue()`) must fit 80x25 together with the login prompt (the console itself is 85x32: 1024x768, Terminus 12x24); check a screendump
after changing it. Backslashes in the issue file are agetty escapes (`\\` shows as `\`).

`PRIVACY.md` promises no telemetry. Adding any (planned: Plausible events, see the TaskNotes task
"BPP — wbudować telemetrię w bpp-wsl i bpp-vm") requires updating PRIVACY.md and README in the same change.

Anything new shipped in the image (a package, a binary, a container image) must show up in the licences
list: dpkg packages and container images are collected automatically; software installed outside dpkg needs
an entry in `bpp-licencje` (see `extras()` and `built_from_source()`).
