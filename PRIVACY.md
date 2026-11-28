# Polityka prywatności — BPP jako maszyna wirtualna

*English version below.*

Dotyczy obrazów maszyny wirtualnej `bpp-vm-<wersja>.*` z tego repozytorium.

**Maszyna nie zbiera i nie wysyła żadnych danych o Tobie, o Twoim komputerze
ani o danych w BPP.** Nie ma telemetrii, statystyk użycia ani automatycznych
raportów błędów. Obrazy BPP są w maszynie od początku, więc do działania nie
potrzebuje internetu; łączy się z nim tylko wtedy, gdy sam to zrobisz
(np. `apt upgrade` łączy się z serwerami Debiana, `docker pull` z Docker Hub).

**Ogłoszenia w sieci lokalnej.** Żeby dało się ją znaleźć bez wpisywania
adresu IP, maszyna ogłasza się w sieci lokalnej, w której działa: mDNS/Bonjour
(nazwa `bpp.local`), SSDP/UPnP (urządzenie w Eksploratorze Windows → Sieć)
i WS-Discovery (komputer BPP w Sieci Windows). Ogłoszenia zawierają nazwę
maszyny, jej adres IP, adres BPP i wersję obrazu maszyny — widzi je każde
urządzenie w tej samej sieci lokalnej. Nie wychodzą poza nią (to pakiety
multicast, których routery nie przekazują dalej) i nic nie trafia do
internetu ani do IPLweb. Wyłączenie: `sudo bpp-ctl ogloszenia wylacz`.

**Kopie zapasowe.** Maszyna codziennie zapisuje kopię bazy BPP i wgranych
plików — czyli także danych osobowych, które wpiszesz do BPP — na własnym
dysku (`/srv/bpp-kopie`, 7 ostatnich kopii) i udostępnia je w sieci
lokalnej tylko do odczytu, wyłącznie z hasłem (udział `kopie`, użytkownik
`bpp`, bez dostępu gościnnego). Hasło jest losowane przy pierwszym
uruchomieniu każdej kopii maszyny i **jest pokazywane na ekranie konsoli
maszyny** — każdy, kto widzi konsolę, widzi hasło. Kopie nigdzie nie są
wysyłane; jeśli kopiujesz je poza maszynę, odpowiadasz za ich ochronę.

Raport `sudo bpp-ctl diag` powstaje tylko na Twoje polecenie i nigdzie go
nie wysyła; jeśli prześlesz go na support@iplweb.pl, IPLweb używa go
wyłącznie do rozwiązania zgłoszonego problemu.

Kontakt: IPLweb, support@iplweb.pl, [bpp.iplweb.pl](https://bpp.iplweb.pl/).

---

# Privacy policy — BPP virtual machine

Covers the `bpp-vm-<version>.*` virtual machine images from this repository.

**The machine does not collect or send any data about you, your computer or
your BPP data.** There is no telemetry, no usage statistics and no automatic
crash reporting. The BPP images are inside the machine from the start, so it
needs no internet connection to work; it connects only when you make it do
so (e.g. `apt upgrade` contacts Debian's servers, `docker pull` Docker Hub).

**Announcements in the local network.** So that it can be found without
typing its IP address, the machine announces itself in the local network it
runs in: mDNS/Bonjour (the name `bpp.local`), SSDP/UPnP (a device in Windows
Explorer → Network) and WS-Discovery (the computer BPP in the Windows
Network). The announcements carry the machine's name, its IP address, the
BPP address and the version of the machine image — every device in the same
local network can see them. They do not leave it (they are multicast packets
that routers do not forward) and nothing goes to the internet or to IPLweb.
To switch them off: `sudo bpp-ctl ogloszenia wylacz`.

**Backups.** Every day the machine saves a copy of the BPP database and the
uploaded files — so also any personal data you enter into BPP — on its own
disk (`/srv/bpp-kopie`, the last 7 copies) and shares them in the local
network read-only, with a password only (share `kopie`, user `bpp`, no guest
access). The password is generated at the first boot of each copy of the
machine and **is shown on the machine's console screen** — anyone who can see
the console can see the password. Backups are not sent anywhere; if you copy
them off the machine, protecting them is up to you.

The `sudo bpp-ctl diag` report is made only when you run it and is not sent
anywhere; if you send it to support@iplweb.pl, IPLweb uses it only to solve
the reported problem.

Contact: IPLweb, support@iplweb.pl, [bpp.iplweb.pl](https://bpp.iplweb.pl/).
