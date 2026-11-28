# BPP jako maszyna wirtualna — do testów

<p>
  <a href="https://bpp.iplweb.pl/"><img src="https://raw.githubusercontent.com/iplweb/bpp-wsl/main/installer/assets/logo.png" alt="Bibliografia Publikacji Pracowników" height="72"></a>
</p>

**Gotowa maszyna wirtualna z BPP (Bibliografią Publikacji Pracowników).**
Importujesz jeden plik do VirtualBoxa, VMware albo Proxmoxa, uruchamiasz i po
kilku minutach otwierasz BPP w przeglądarce. W środku: Debian 13, Docker
i komplet usług BPP (aplikacja, PostgreSQL, Redis, zadania w tle, nginx).
Obrazy BPP są już w maszynie, więc pierwszy start nie pobiera nic z internetu.

Więcej o BPP: **[bpp.iplweb.pl](https://bpp.iplweb.pl/)** · na Windowsie:
[bpp-wsl](https://github.com/iplweb/bpp-wsl)

## ⚠️ To jest instalacja do TESTÓW, nie do pracy produkcyjnej

**Do czego służy:** obejrzenie i przetestowanie BPP przed decyzją o wdrożeniu,
szkolenie, pokaz, próby importu i raportów na danych testowych.

**Do czego się NIE nadaje:** prawdziwa bibliografia uczelni (brak kopii
zapasowych, konfiguracja nastawiona na wygodę testów), dostęp z internetu
(certyfikat jest wystawiony lokalnie).

Do pracy produkcyjnej: [bpp-deploy](https://github.com/iplweb/bpp-deploy) —
szczegóły na [bpp.iplweb.pl](https://bpp.iplweb.pl/).

## Pobieranie

Pliki są w [Releases](https://github.com/iplweb/bpp-vm/releases):

| Plik | Dla |
|---|---|
| `bpp-vm-<wersja>.ova` | **VirtualBox**, **VMware** Workstation/Player/ESXi, **Proxmox** (import OVA) |

**Windows:** zamiast maszyny wirtualnej użyj
[bpp-wsl](https://github.com/iplweb/bpp-wsl) — instalator BPP dla Windowsa,
działa też na Windows Home (bez Hyper-V).

**Mac z procesorem Apple M (M1, M2, …) nie jest obsługiwany** — obraz jest
dla procesorów x64.

## Wymagania

- komputer x64 z włączoną wirtualizacją sprzętową (VT-x / AMD-V) — nie Mac
  z procesorem Apple M,
- dla maszyny: **4 GB RAM** i **2 rdzenie** (tyle jest ustawione w OVA), do
  ~15 GB miejsca na dysku (dysk maszyny rośnie do 40 GB w miarę zapisu),
- sieć lokalna z DHCP — maszyna dostaje własny adres (sieć „mostkowa”).

## Uruchomienie w VirtualBoxie

1. **Plik → Importuj urządzenie wirtualne…**, wskaż `bpp-vm-<wersja>.ova`,
   **Dalej → Zakończ**.
2. Uruchom maszynę **BPP**. Pierwszy start trwa kilka minut (tworzenie bazy
   danych). Postęp i adres BPP widać na ekranie konsoli maszyny:

   ```
   Stan:    ● BPP działa
   Adres:   https://192.168.1.57/
   ```

   Pod logo BPP: stan (zielony — działa, żółty — trwa uruchamianie,
   czerwony — błąd) i adres, pod którym BPP jest dostępne.
3. Otwórz ten adres w przeglądarce. Ostrzeżenie o certyfikacie jest normalne
   (certyfikat wystawia maszyna) — **Zaawansowane → Przejdź do…**, albo
   zaimportuj certyfikat CA z `http://<adres>/bpp-ca.crt` jako zaufany urząd.
4. **Kreator konfiguracji BPP**: załóż konto administratora i wpisz dane
   uczelni. Zrób to od razu — dopóki konta nie ma, kreator może otworzyć każdy
   w sieci lokalnej.

**Sieć nie daje adresu** (sieć firmowa, Wi-Fi z ograniczeniami)? Przełącz
kartę sieciową maszyny na **NAT** i przekieruj port:

```
VBoxManage modifyvm BPP --nic1 nat --natpf1 "bpp,tcp,127.0.0.1,8443,,8443"
```

(przy wyłączonej maszynie) — BPP będzie wtedy pod `https://localhost:8443/`,
tylko na tym komputerze.

## VMware i Proxmox

- **VMware Workstation/Player:** *File → Open…* → plik `.ova` → *Import*.
  Ostrzeżenie o zgodności specyfikacji OVF można pominąć (*Retry*).
- **VMware ESXi / vSphere:** *Deploy OVF Template*.
- **Proxmox VE:** wgraj `.ova` do magazynu z typem zawartości *Import*,
  potem *Import* w interfejsie (albo `qm importovf`).

## KVM / libvirt

Osobnego pliku nie ma — plik `.ova` to zwykłe archiwum tar z dyskiem `.vmdk`
w środku. Wypakuj dysk i przekonwertuj go do qcow2:

```bash
tar xf bpp-vm-<wersja>.ova bpp-vm-disk1.vmdk
qemu-img convert -O qcow2 bpp-vm-disk1.vmdk bpp.qcow2
```

Potem utwórz maszynę wokół `bpp.qcow2` (4 GB RAM, 2 rdzenie, BIOS lub UEFI,
sieć mostkowa), np. `virt-install --import --disk bpp.qcow2 --osinfo debian13
--memory 4096 --vcpus 2 …`.

## Dane demo

Fikcyjna uczelnia do testów: ok. 200 autorów i 1500 publikacji, do wyboru
motyw `realistyczny`, `lem` albo `wiedzmin`. Generowanie trwa kilka minut.

**W kreatorze konfiguracji BPP** (`https://<adres>/setup`): zaraz po
utworzeniu konta administratora kreator proponuje utworzenie danych demo —
wybierz motyw i potwierdź. (Ten krok jest w kreatorze od kolejnego wydania
BPP.)

**Z konsoli maszyny** — po zalogowaniu (użytkownik `bpp`, hasło `bpp` — system
każe je zmienić):

```
sudo bpp-ctl demo lem          # realistyczny | lem | wiedzmin
```

## Obsługa

| Polecenie | Co robi |
|---|---|
| `sudo bpp-ctl compose ps` | stan usług |
| `sudo bpp-ctl compose logs -f appserver` | logi aplikacji (`workerserver`, `webserver`, `dbserver`, …) |
| `sudo systemctl restart bpp` | ponowne uruchomienie BPP |
| `sudo bpp-ctl diag \| less` | raport diagnostyczny — do zgłoszenia na support@iplweb.pl |
| `sudo bpp-ctl ca-cert` | certyfikat lokalnego CA (PEM) |
| `sudo systemctl enable --now ssh` | włącza SSH (domyślnie wyłączone) |

Zmienił się adres IP maszyny? Uruchom ją ponownie (albo `sudo systemctl
restart bpp`) — certyfikat i lista dozwolonych adresów odświeżą się same.

## Jak to działa w środku

- Debian 13 (obraz „generic” z cloud.debian.org), Docker CE, stos BPP
  w `/opt/bpp` (ten sam co w [bpp-wsl](https://github.com/iplweb/bpp-wsl)).
- `bpp.service` przy każdym starcie uruchamia `/opt/bpp/bin/bpp-boot`. Przy
  pierwszym starcie danej kopii maszyny powstają **jej własne** hasło bazy,
  `SECRET_KEY`, klucze SSH i lokalne CA — obraz nie zawiera żadnych sekretów.
- nginx: 443 (https), 8443 (to samo, dla NAT z przekierowaniem portu),
  80 (przekierowanie na https i certyfikat CA). HSTS wyłączony celowo.
- Sprzęt w OVA to wspólny mianownik hipernadzorców: BIOS, dysk SCSI LSI Logic,
  karta Intel E1000, sieć mostkowa. Obraz bootuje też w trybie UEFI.
- Ekran konsoli (logo, stan, adres) to plik `/etc/issue.d/50-bpp.issue`,
  który `bpp-boot` przepisuje przy każdej zmianie stanu.

---

# Dla programistów

## Budowanie

Linux x64 z KVM (`/dev/kvm`), `qemu-system-x86_64`, `qemu-img`,
`genisoimage` (lub `xorriso`), `jq`, `curl`.

```bash
build/build-image.sh 202611.1409 0.1.0   # -> dist/bpp-vm-0.1.0.qcow2 (obraz główny)
build/make-ova.sh 0.1.0                  # -> dist/bpp-vm-0.1.0.ova
```

Wydawany jest **tylko plik OVA** (do Releases trafia `bpp-vm-<wersja>.ova`).
`build/make-vhdx.sh 0.1.0` (dysk Hyper-V, `dist/bpp-vm-0.1.0-hyperv.zip`)
zostaje w repozytorium jako opcja, ale nie jest wydawany — na Windowsie
polecamy [bpp-wsl](https://github.com/iplweb/bpp-wsl).

`build-image.sh` uruchamia obraz Debiana raz w QEMU bez ekranu: cloud-init
znajduje płytę CIDATA z plikami `appliance/` i `build/provision.sh`, który
instaluje Dockera, pobiera obrazy BPP, sprząta wszystko, co specyficzne dla
maszyny, i wyłącza VM. Logi: `dist/work/provision.log` (provisioning)
i `dist/work/console.log` (konsola systemu).
OVA powstaje z obrazu głównego przez `qemu-img convert`.

Logo na ekranie konsoli (`appliance/opt/bpp/share/logo.ansi`) generuje
`python3 build/make-logo.py > appliance/opt/bpp/share/logo.ansi` — ikona
narysowana w skrypcie jako pixel art, 16 kolorów konsoli Linuksa.

Tag obrazów BPP (`RRRRMM.NNNN`, nie `latest`):

```bash
curl -s "https://hub.docker.com/v2/repositories/iplweb/bpp_appserver/tags?page_size=20&ordering=last_updated" | jq -r '.results[].name'
```

## Licencja

To repozytorium: [MIT](LICENSE) — polskie tłumaczenie w
[LICENSE-PL.txt](LICENSE-PL.txt). Oprogramowanie BPP ma własną licencję MIT.
