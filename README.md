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

**Do czego się NIE nadaje:** prawdziwa bibliografia uczelni (kopie zapasowe
leżą na dysku tej samej maszyny — awaria dysku albo skasowanie maszyny zabiera
je razem z bazą; konfiguracja nastawiona na wygodę testów), dostęp z internetu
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
   Adres:   https://bpp.local/  lub  https://192.168.1.57/
   ```

   Pod logo BPP: stan (zielony — działa, żółty — trwa uruchamianie,
   czerwony — błąd), adresy, pod którymi BPP jest dostępne, i udział
   z kopiami zapasowymi (z hasłem).
3. Otwórz `https://bpp.local/` w przeglądarce (nie działa? — adres IP, zob.
   [niżej](#adres-bpplocal-i-sieć-w-eksploratorze-windows)). Ostrzeżenie o certyfikacie jest normalne
   (certyfikat wystawia maszyna) — **Zaawansowane → Przejdź do…**, albo
   zaimportuj certyfikat CA z `http://<adres>/bpp-ca.crt` jako zaufany urząd.
4. **Kreator konfiguracji BPP**: załóż konto administratora, a potem utwórz
   dane demo (fikcyjna uczelnia, motyw do wyboru) albo wpisz dane swojej
   uczelni. Zrób to od razu — dopóki konta nie ma, kreator może otworzyć każdy
   w sieci lokalnej.

**Sieć nie daje adresu** (sieć firmowa, Wi-Fi z ograniczeniami)? Przełącz
kartę sieciową maszyny na **NAT** i przekieruj port:

```
VBoxManage modifyvm BPP --nic1 nat --natpf1 "bpp,tcp,127.0.0.1,8443,,8443"
```

(przy wyłączonej maszynie) — BPP będzie wtedy pod `https://localhost:8443/`,
tylko na tym komputerze.

## Adres bpp.local i Sieć w Eksploratorze Windows

Maszyna ogłasza się w sieci lokalnej, więc nie trzeba przepisywać adresu IP:

- **`https://bpp.local/`** — nazwa w sieci lokalnej (mDNS/Bonjour). Działa
  na Windows 10/11, macOS, iOS, Androidzie i Linuksie z mDNS. Jeśli w tej
  samej sieci jest druga kopia maszyny, ta, która wystartuje później, dostaje
  nazwę `bpp-2.local` — konsola pokazuje, którą nazwę ma ta maszyna.
- **Eksplorator Windows → Sieć**: maszyna pojawia się jako urządzenie
  „BPP — Bibliografia Publikacji Pracowników” (grupa *Inne urządzenia*) —
  dwuklik otwiera BPP w przeglądarce — oraz jako komputer **BPP** z udziałem
  `kopie`. W Windowsie musi być włączone *Odnajdowanie sieci* (sieć ustawiona
  jako prywatna).
- **macOS, Finder → Sieć**: komputer BPP z udziałem `kopie`.

Gdy nazwa nie działa (sieć blokuje multicast, np. część sieci firmowych
i Wi-Fi dla gości), użyj adresu IP z ekranu konsoli — działa zawsze.

Ogłoszenia można wyłączyć (BPP zostaje pod adresem IP):

```
sudo bpp-ctl ogloszenia wylacz     # z powrotem: sudo bpp-ctl ogloszenia wlacz
```

## Kopie zapasowe

Codziennie o 02:30 (a gdy maszyna była wtedy wyłączona — zaraz po jej
uruchomieniu) maszyna robi kopię bazy danych BPP i plików wgranych do BPP do
katalogu `/srv/bpp-kopie`. Zostaje **7 ostatnich kopii**. Ręcznie:
`sudo bpp-ctl backup`.

Każda kopia to dwa pliki: `bpp-RRRR-MM-DD_GGMMSS.dump` (baza, format
`pg_dump -Fc`) i `bpp-RRRR-MM-DD_GGMMSS-media.tar.gz` (pliki).

**Kopie leżą na dysku tej samej maszyny.** Chronią przed pomyłką w BPP, nie
przed awarią dysku ani skasowaniem maszyny — kopiuj je regularnie poza
maszynę. Najprościej z udziału sieciowego (tylko do odczytu):

| | |
|---|---|
| Windows | `\\bpp.local\kopie` albo `\\<adres IP>\kopie` (Eksplorator → pasek adresu) |
| macOS | Finder → *Idź → Połącz z serwerem…* → `smb://bpp.local/kopie` |
| użytkownik | `bpp` |
| hasło | na ekranie konsoli maszyny, albo `sudo bpp-ctl kopie-haslo` |

Hasło do udziału jest losowane przy pierwszym uruchomieniu każdej kopii
maszyny (nie ma go w obrazie) i jest inne niż hasło logowania do konsoli.
**Widać je na ekranie konsoli maszyny** — każdy, kto widzi konsolę (np. okno
VirtualBoxa), widzi hasło do kopii z danymi osobowymi. Nowe hasło:
`sudo bpp-ctl kopie-haslo --nowe`. Gościnnego dostępu nie ma; udział działa
tylko w sieci lokalnej (SMB2 i nowsze).

### Odtwarzanie z kopii

Na tej samej maszynie (zastępuje obecną bazę i pliki; najpierw sama robi
kopię obecnego stanu — `przed-odtworzeniem-….dump`):

```
ls /srv/bpp-kopie
sudo bpp-ctl restore bpp-2026-11-28_023000.dump --potwierdzam
```

Plik `-media.tar.gz` o tej samej nazwie, jeśli jest obok, jest odtwarzany
razem z bazą. Kopie `przed-odtworzeniem-…` nie są kasowane automatycznie —
usuń je ręcznie (`sudo rm /srv/bpp-kopie/przed-odtworzeniem-…`), gdy nie są
już potrzebne. Kopię skopiowaną z innej maszyny wgraj najpierw do
`/srv/bpp-kopie` (np. przez `scp` po włączeniu SSH) i podaj pełną ścieżkę.

Na innym serwerze PostgreSQL (wersja 18 lub nowsza):
`pg_restore --no-owner -d <pusta baza> bpp-….dump`.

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

Fikcyjna uczelnia do testów: ok. 200 autorów i 1500 publikacji, w jednym
z kilku motywów. Generowanie trwa kilka minut.

**W kreatorze konfiguracji BPP** (`https://<adres>/setup`): zaraz po
utworzeniu konta administratora kreator proponuje utworzenie danych demo —
wybierz motyw i potwierdź; postęp widać na ekranie.

**Z konsoli maszyny** — po zalogowaniu (użytkownik `bpp`, hasło `bpp` — system
każe je zmienić):

```
sudo bpp-ctl demo trylogia
```

Motywy: `realistyczny`, `mitologia`, `trylogia`, `lalka`, `pan-tadeusz`,
`andersen`, `dostojewski`, `guliwer`, `verne`, `fredro`, `legendy`, `alicja`
i `miks` (wszystkie fabularne naraz).

## Dołączone oprogramowanie i licencje

Maszyna zawiera oprogramowanie wielu autorów (Debian, Docker, PostgreSQL,
Redis, nginx, Python i biblioteki, BPP, VirtualBox Guest Additions), każde na
własnej licencji. Pełny spis z tekstami licencji powstaje przy budowie obrazu
(`/opt/bpp/bin/bpp-licencje`) i jest:

- w przeglądarce: **`http://<adres>/licencje-vm/`** (też po https) — link jest
  na ekranie konsoli i w stopce każdej strony BPP w tej maszynie,
- w maszynie: `/opt/bpp/share/licencje/` (`LICENCJE.txt` do czytania
  w konsoli: `less /opt/bpp/share/licencje/LICENCJE.txt`).

**Kod źródłowy** składników GPL/LGPL: przy każdym pakiecie jest link do
źródeł dokładnie tej wersji (snapshot.debian.org, repozytoria producentów),
a strona zawiera pisemną ofertę przesłania źródeł na prośbę przez 3 lata
(IPLweb Michał Pasternak, Dominów 115M-2, 20-388 Lublin).

Stopkę z linkiem dokłada nginx tej maszyny — samo BPP nie jest zmienione,
inne instalacje BPP jej nie mają.

## Obsługa

| Polecenie | Co robi |
|---|---|
| `sudo bpp-ctl compose ps` | stan usług |
| `sudo bpp-ctl compose logs -f appserver` | logi aplikacji (`workerserver`, `webserver`, `dbserver`, …) |
| `sudo systemctl restart bpp` | ponowne uruchomienie BPP |
| `sudo bpp-ctl diag \| less` | raport diagnostyczny — do zgłoszenia na support@iplweb.pl |
| `sudo bpp-ctl ca-cert` | certyfikat lokalnego CA (PEM) |
| `sudo bpp-ctl backup` | kopia zapasowa teraz (codziennie robi się sama o 02:30) |
| `sudo bpp-ctl restore <plik.dump> --potwierdzam` | odtworzenie z kopii |
| `sudo bpp-ctl kopie-haslo` | hasło do udziału `\\bpp.local\kopie` (`--nowe` — nowe hasło) |
| `sudo bpp-ctl ogloszenia wylacz` | wyłącza ogłoszenia w sieci lokalnej (`bpp.local`, Sieć w Windows); `wlacz` — włącza |
| `sudo systemctl enable --now ssh` | włącza SSH (domyślnie wyłączone) |

Zmienił się adres IP maszyny albo jej nazwa `.local`? W ciągu ok. 2 minut
certyfikat i lista dozwolonych adresów odświeżą się same (aplikacja
uruchomi się wtedy ponownie).

## Jak to działa w środku

- Debian 13 (obraz „generic” z cloud.debian.org), Docker CE, stos BPP
  w `/opt/bpp` (ten sam co w [bpp-wsl](https://github.com/iplweb/bpp-wsl)).
- `bpp.service` przy każdym starcie uruchamia `/opt/bpp/bin/bpp-boot`. Przy
  pierwszym starcie danej kopii maszyny powstają **jej własne** hasło bazy,
  `SECRET_KEY`, klucze SSH, lokalne CA i hasło do udziału z kopiami — obraz
  nie zawiera żadnych sekretów. Lokalne CA podpisuje tylko `localhost`, nazwy
  `.local` i adresy IP.
- nginx: 443 (https), 8443 (to samo, dla NAT z przekierowaniem portu),
  80 (przekierowanie na https i certyfikat CA). HSTS wyłączony celowo.
- Ogłoszenia w sieci lokalnej: Avahi (mDNS `bpp.local`, usługi DNS-SD
  `_https._tcp`, `_http._tcp`, `_smb._tcp`; 5353/udp), `bpp-ssdp`
  (`/opt/bpp/bin/bpp-ssdp`, urządzenie UPnP dla Eksploratora Windows;
  1900/udp, opis urządzenia na 49494/tcp), `wsdd2` (WS-Discovery;
  3702/udp i 3702/tcp). Samba (445/tcp): jeden udział `kopie`, tylko do
  odczytu. Usługi słuchają tylko na interfejsach sieci lokalnej (nie na
  mostkach Dockera); zapory w maszynie nie ma.
- `bpp-backup.timer` (codziennie 02:30) → `bpp-ctl backup`;
  `bpp-refresh.timer` (co 2 min) → `bpp-boot refresh`: nowy adres IP lub
  nazwa `.local` → nowy certyfikat i lista dozwolonych adresów.
- Identyfikatory tej kopii maszyny (hasło udziału, uuid urządzenia UPnP
  i WS-Discovery, SID Samby) powstają przy jej pierwszym uruchomieniu
  (`/var/lib/bpp`, `/var/lib/samba`).
- Sprzęt w OVA to wspólny mianownik hipernadzorców: BIOS, dysk SCSI LSI Logic,
  karta Intel E1000, sieć mostkowa. Obraz bootuje też w trybie UEFI.
- Ekran konsoli (logo, stan, adres) to plik `/etc/issue.d/50-bpp.issue`,
  który `bpp-boot` przepisuje przy każdej zmianie stanu.
- Konsola ma stałą rozdzielczość 1024x768 i czcionkę Terminus 12x24
  (85x32 znaki) na każdym hipernadzorcy.
- Narzędzia gościa: `open-vm-tools` (VMware), `qemu-guest-agent`,
  `hyperv-daemons` oraz z VirtualBox Guest Additions sam `VBoxService`
  (synchronizacja czasu, adres IP i system widoczne w VirtualBoxie,
  wyłączanie z poziomu VirtualBoxa) w wersji aktualnej w chwili budowy.
  Moduły jądra są te wbudowane w jądro Debiana — nic się nie kompiluje,
  aktualizacja jądra ich nie psuje. Informacje dla VirtualBoxa (adres IP,
  wersja systemu) trafiają tylko do programu VirtualBox na tym samym
  komputerze, nigdzie dalej.

---

# Dla programistów

## Budowanie

Linux x64 z KVM (`/dev/kvm`), `qemu-system-x86_64`, `qemu-img`,
`genisoimage` (lub `xorriso`), `jq`, `curl`.

**Nie buduj przy działającej maszynie VirtualBoxa** na tym samym komputerze:
VirtualBox i KVM naraz powodują losowe błędy jądra w maszynie budującej
(„stack guard page”, „double fault”) i budowa się przerywa.

```bash
build/build-image.sh 202611.1409 0.1.0   # -> dist/bpp-vm-0.1.0.qcow2 (obraz główny)
build/make-ova.sh 0.1.0                  # -> dist/bpp-vm-0.1.0.ova
```

Wydawany jest **tylko plik OVA** (do Releases trafia `bpp-vm-<wersja>.ova`).

**Wydanie** buduje GitHub Actions (`.github/workflows/release.yml`, runner
z KVM), więc 1,7 GB nie idzie przez łącze programisty: push tagu `v<wersja>`
(tag obrazów BPP ze zmiennej repo `BPP_IMAGE_TAG`) albo ręcznie: Actions →
release → Run workflow (wersja, tag obrazów). Wersja z sufiksem (`0.2.0-rc1`)
wychodzi jako pre-release. Pliki zostają tylko w **3 najnowszych wydaniach**
— starsze zachowują opis, ich OVA jest usuwany. Limit pliku w Releases to
2 GiB; workflow przerywa się, jeśli OVA go przekroczy.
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
narysowana w skrypcie jako pixel art, 16 kolorów konsoli Linuksa. Ta sama
ikona jako PNG dla urządzenia UPnP: `python3 build/make-logo.py --png 48 >
appliance/opt/bpp/share/bpp-48.png` (i `--png 120`).

Tag obrazów BPP (`RRRRMM.NNNN`, nie `latest`):

```bash
curl -s "https://hub.docker.com/v2/repositories/iplweb/bpp_appserver/tags?page_size=20&ordering=last_updated" | jq -r '.results[].name'
```

## Licencja

To repozytorium: [MIT](LICENSE) — polskie tłumaczenie w
[LICENSE-PL.txt](LICENSE-PL.txt). Oprogramowanie BPP ma własną licencję MIT.
