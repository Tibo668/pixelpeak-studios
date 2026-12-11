# Werklog – PixelPeak Studios

Ruwe chronologische notities: wat gedaan, waarom en wat waargenomen.
Basis voor procesdossier, installatie-runbook, IP-plan en VM-inventaris.

---

## 2026-12-01 – Proxmox verkennen (stap 1)

**Wat:** de Proxmox-node bekeken via de webinterface (Summary, Network, DNS, opslag). Niets gewijzigd.

**Waarom:** eerst de resourcegrenzen (§4.1) en de netwerkgegevens kennen voor er iets wordt aangemaakt. De managementinterface van Proxmox mag niet gewijzigd worden.

**Waarnemingen:**

| Gegeven | Waarde |
|---|---|
| Node | `EnterpriseNetworking` |
| Versie | pve-manager 9.2.2, kernel 7.0.2-6-pve |
| CPU | 5 × Intel Core Processor (Broadwell), 1 socket |
| RAM | 14,57 GiB totaal, ~2,09 GiB in gebruik door de host |
| Opslag `/` | 71,69 GiB, 4,59 GiB gebruikt |
| Swap | geen (N/A) |
| ZFS | ja (ZFS ARC zichtbaar in geheugengrafiek), opslag `local-zfs` |
| Netwerk | `vmbr0` (Linux bridge op `ens18`), **10.20.27.10/24**, gateway **10.20.0.1** |
| DNS | 10.20.0.1, zoekdomein `lan` |
| ISO's | geen aanwezig |

**Vaststellingen / beslissingen:**

- Proxmox zelf heeft **10.20.27.10**, ingesteld door de docent. Dat valt **buiten** ons groepsblok 10.20.27.190–.199. We wijzigen dit niet (§4.1: managementinterface niet wijzigen). Te melden in IP-plan en eventueel aan de docent.
- Gevolg: **.190 wordt reserve**. VM-adressen blijven .191 `edge01`, .192 `media01`, .193 `game01`.
- VM's krijgen masker **/16** (eis §5.2), gateway en DNS **10.20.0.1**. Proxmox zelf staat op /24; dat is de keuze van de docent.
- De Proxmox-machine is zelf een VM (NIC `ens18`, virtuele CPU) → **nested virtualization**. Controle via de shell niet mogelijk; wordt vastgesteld bij de eerste VM-start.
- Resourcebudget: VM's samen 5 vCPU / 10,5 GB RAM / 50 GB disk. Overblijvend RAM ~4 GiB voor de host: voldoende. Overblijvende opslag ~17 GB ≥ 15 GB vereist: krap → geen grotere disks, geen extra snapshots, basis-VM later verwijderen.
- Melding "Enterprise repository needs valid subscription" genegeerd: betreft updates van de host, buiten scope.

---

## 2026-12-01 – Debian-ISO downloaden (stap 2a)

**Wat:** `debian-13.8.0-amd64-netinst.iso` (758 MiB) via *local → ISO Images → Download from URL* rechtstreeks op Proxmox gezet.

Bron: `https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-13.8.0-amd64-netinst.iso`

**Waarom:**

- Debian 13 "trixie" is de huidige stabiele versie.
- Netinst = minimale installatie: alleen de noodzakelijke software (§6.1).
- Rechtstreeks downloaden op Proxmox: sneller dan via de laptop downloaden en daarna uploaden.

---

## 2026-12-01 – Basis-VM aanmaken (stap 2b)

**Wat:** VM `9000 debian-base` aangemaakt als sjabloon voor de drie VM's.

| Instelling | Waarde | Reden |
|---|---|---|
| VM ID / naam | 9000 / `debian-base` | hoog ID = herkenbaar als basis, geen echte server |
| BIOS / machine | SeaBIOS / i440fx (standaard) | eenvoudig, volstaat |
| CPU | 1 core, type x86-64-v2-AES | klonen krijgen later hun eigen aantal |
| RAM | 1,5 GiB, ballooning **uit** (balloon=0) | geen geheugenovercommit (§4.1) |
| Schijf | `local-zfs`, 10 GiB, VirtIO SCSI single, discard aan, iothread | thin provisioning op ZFS; klein beginnen (vergroten kan, verkleinen niet) |
| Netwerk | VirtIO, bridge `vmbr0` | enige toegelaten bridge, VirtIO vereist (§5.2) |
| QEMU Guest Agent | aan | Proxmox ziet IP en kan netjes afsluiten |
| ISO | `debian-13.8.0-amd64-netinst.iso` | |

**Waarom een basis-VM:** één keer Debian installeren en bijwerken, daarna drie keer klonen (*Full Clone*) naar `edge01`, `media01` en `game01`. Dat is sneller, de VM's zijn identiek en de werkwijze is reproduceerbaar (§6.1: "kloon een minimale template"). Na het klonen wordt de basis-VM **verwijderd** wegens beperkte opslag en de eis "geen onnodige VM's" (§4.1).

**Opmerking:** de NIC heeft `firewall=1` (Proxmox-firewall per VM). Die doet niets zolang de datacenter-firewall uit staat. De eigenlijke filtering gebeurt later op de VM's zelf.

---

## 2026-12-01 – Debian installeren op de basis-VM (stap 3)

**Resultaat:** Debian GNU/Linux 13 (trixie), kernel 6.12.118+deb13-amd64. **Nested virtualization werkt**: de VM start en draait met KVM.

**Keuzes in de installer:**

| Scherm | Keuze | Reden |
|---|---|---|
| Taal / locale | English, **en_US.UTF-8** | Engelse foutmeldingen zijn makkelijker op te zoeken; UTF-8 voor correcte tekens |
| Toetsenbord | Belgian (azerty) | komt overeen met de laptop |
| Netwerk | manueel: 10.20.27.194/16, gateway en DNS 10.20.0.1 | vaste adressen in het lab; .194 = tijdelijk reserveadres voor de basis-VM |
| Hostname / domein | `debian-base` / `pixelpeak.test` | |
| Root-wachtwoord | **leeg** | root wordt vergrendeld, de eerste gebruiker krijgt `sudo` (niet-rootaccount met sudo, §6.1) |
| Gebruiker | `student` | tijdelijk voor de basis-VM; later persoonlijke accounts per teamlid |
| Partitionering | guided, hele schijf, één partitie | eenvoudig, volstaat voor 10 GiB |
| Extra media | No | netinst haalt pakketten van de mirror |
| Mirror | Belgium, `deb.debian.org` | |
| Software | **alleen** SSH server + standard system utilities, **geen desktop** | alleen noodzakelijke software (§6.1); bespaart RAM, schijf en aanvalsoppervlak |
| GRUB | Yes, `/dev/sda` | bootloader op de enige schijf |
| Na installatie | ISO losgekoppeld (CD/DVD → Do not use any media) | voorkomt dat de installer opnieuw opstart |

**Baseline-test: sudo en vergrendelde root**

| # | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| 1 | `groups` | gebruiker zit in `sudo` | `student cdrom floppy sudo audio dip video plugdev users netdev` | PASS |
| 2 | `sudo whoami` | `root`, met eigen wachtwoord | `root` | PASS |
| 3 | `sudo passwd -S root` | status `L` (locked) | `root L 2026-12-01 0 99999 7 -1` | PASS |
| 4 | `su -` (negatieve test) | `Authentication failure` | `su: Authentication failure` | PASS |

**Conclusie:** beheer gebeurt via een persoonlijk account met sudo. Rechtstreeks root worden is niet mogelijk. Nog te testen zodra SSH werkt: `ssh root@…` moet geweigerd worden.

---

## 2026-12-01 – Basis-VM afwerken (stap 4)

**Wat:**

```bash
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y qemu-guest-agent curl ca-certificates
```

**Waarom:**

- updates in de basis-VM, zodat alle klonen meteen up-to-date zijn (§6.1 punt 4);
- `qemu-guest-agent`: Proxmox ziet het IP en kan de VM netjes afsluiten;
- `curl`: voor webtests;
- `ca-certificates`: veilig downloaden via HTTPS (o.a. de Docker-repository).

**Waarneming / probleem:** `systemctl enable --now qemu-guest-agent` meldde "unit files have no installation config". Dat is geen fout: de service is *static* en start automatisch zodra het virtio-agentkanaal van Proxmox aanwezig is. De meldingen `systemd-ssh-generator … AF_VSOCK` zijn onschuldige kernelberichten in de console (geen vsock-apparaat aanwezig).

**Controles:**

| Controle | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| guest agent | `systemctl status qemu-guest-agent` | active (running) | active (running), static | PASS |
| tijdsynchronisatie | `timedatectl` | synchronized: yes, NTP active | `System clock synchronized: yes`, `NTP service: active`, Europe/Brussels | PASS |
| listenerinventaris vóór installatie | `ss -tulpn` | alleen TCP 22 | `0.0.0.0:22` en `[::]:22` LISTEN, verder niets | PASS |

**Les:** `ss -tulpn` zonder `sudo` toont het proces niet. Voor de inventarissen voortaan `sudo ss -tulpn` gebruiken.

---

## 2026-12-01 – Klonen (stap 5) en resources (stap 6)

**Wat:** de basis-VM uitgeschakeld (`sudo poweroff`) en drie keer gekloond naar `101 edge01`, `102 media01` en `103 game01` op `local-zfs`.

**Waarom:**

- een kloon van een uitgeschakelde VM is consistent (geen half geschreven bestanden);
- Proxmox maakt van een gewone VM altijd een *Full Clone*: zelfstandig, dus de basis-VM kan later verwijderd worden;
- ID-schema: 1xx = echte servers, 9000 = basis.

**Resources (§5.1):**

| VM | vCPU | RAM | Disk |
|---|---:|---:|---:|
| 101 `edge01` | 1 | 1536 MiB | 10 GiB |
| 102 `media01` | 2 | 5632 MiB | 28 GiB (10 + 18) |
| 103 `game01` | 2 | 3584 MiB | 12 GiB (10 + 2) |
| **Totaal** | **5** | **10,5 GiB** | **50 GiB** |

Ballooning blijft uit (mee gekloond). De klonen niet tegelijk gestart: ze hadden allemaal hetzelfde IP (.194), dezelfde hostname, machine-id en SSH-host-keys.

---

## 2026-12-01 – `edge01` personaliseren (stap 7)

**Wat (alleen `edge01` gestart):**

```bash
sudo sed -i 's/10.20.27.194/10.20.27.191/' /etc/network/interfaces
sudo hostnamectl set-hostname edge01
sudo sed -i 's/debian-base/edge01/g' /etc/hosts
sudo rm /etc/machine-id && sudo systemd-machine-id-setup
sudo rm /etc/ssh/ssh_host_* && sudo dpkg-reconfigure openssh-server
sudo reboot
```

**Waarom:**

- **eigen IP**: voorkomt een IP-conflict tussen de klonen;
- **hostname** ook in `/etc/hosts`: anders kan sudo de naam niet oplossen;
- **nieuwe machine-id**: unieke identiteit voor systemd en de logs;
- **nieuwe SSH-host-keys**: elke server een eigen vingerafdruk, zodat clients ze kunnen onderscheiden (beschermt tegen man-in-the-middle).

**Controles na herstart:**

| Controle | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| hostname | `hostname` | `edge01` | `edge01` | PASS |
| IP | `ip -br a` | 10.20.27.191/16 op ens18 | `ens18 UP 10.20.27.191/16` | PASS |
| gateway | `ping -c 3 10.20.0.1` | antwoord | 3/3 ontvangen, ~0,9 ms | PASS |
| DNS + internet | `ping -c 3 deb.debian.org` | naam opgelost + antwoord | opgelost naar 151.101.66.132, 3/3, ~8 ms | PASS |

Netwerkinterface in de VM's: `ens18`.

---

## 2026-12-01 – `media01` personaliseren (stap 8)

**Wat:** dezelfde stappen als bij `edge01`, met IP **10.20.27.192** en hostname **media01**. Daarna herstart.

**Controles:**

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `hostname` | `media01` | `media01` | PASS |
| `ip -br a` | 10.20.27.192/16 | `ens18 UP 10.20.27.192/16` | PASS |
| `ping -c 3 10.20.0.1` | antwoord gateway | 3/3, ~0,9 ms | PASS |
| `ping -c 3 10.20.27.191` | `media01` bereikt `edge01` | 3/3, ~1,6 ms | PASS |

### Schijf vergroten op `media01` (stap 8.4)

**Probleem:** Proxmox maakte de virtuele schijf 28 GiB, maar Debian gebruikte nog maar 9,4 GiB. `lsblk` toonde: `sda1` 9,4G `/`, `sda2` 1K (extended), `sda5` 583M `[SWAP]`. De swap-partitie stond achter `sda1`, waardoor `sda1` niet kon groeien.

**Overwogen alternatieven:**

| Optie | Beslissing |
|---|---|
| A. swap verwijderen, `sda1` laten groeien | **gekozen**: eenvoudig, standaard, identiek toepasbaar op `game01` |
| B. extra partitie `sda3` op `/var/lib/docker` | verworpen: meer stappen, op `game01` (+2 GiB) te klein |
| C. niets doen | verworpen: slechts 9,4 GiB voor OS, Docker-images, Jellyfin en media |

**Wat:**

```bash
sudo apt install -y parted cloud-guest-utils
sudo swapoff -a
sudo parted -s /dev/sda rm 5
sudo parted -s /dev/sda rm 2
sudo sed -i '/swap/d' /etc/fstab
sudo rm -f /etc/initramfs-tools/conf.d/resume
sudo update-initramfs -u
sudo growpart /dev/sda 1
sudo resize2fs /dev/sda1
```

**Waarom geen swap:** `media01` heeft 5,5 GiB echt RAM, de containers krijgen geheugenlimieten (§6.2), en swap op een virtuele ZFS-schijf vertraagt. De verwijzingen naar de oude swap (`/etc/fstab`, initramfs-resume) zijn verwijderd, anders wacht het opstarten op een swap die niet bestaat.

**Controles:**

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `lsblk` | `sda1` ≈ 28G, geen swap-partitie | `sda1 28G /` | PASS |
| `df -h /` | ≈ 27G beschikbaar | 28G, 1,2G gebruikt, 26G vrij (5 %) | PASS |
| `free -h` | swap 0B | Mem 5,3Gi, Swap 0B | PASS |

---

## 2026-12-01 – `game01` personaliseren + schijf vergroten (stap 9)

**Wat:** zelfde werkwijze als bij `media01`, met IP **10.20.27.193** en hostname **game01**, daarna de schijf vergroten (swap verwijderen, `growpart`, `resize2fs`).

**Problemen en oplossingen:**

1. `sudo growpart /dev/sda 1` werd getypt terwijl `update-initramfs` nog liep en is daardoor niet uitgevoerd. `resize2fs` meldde daarna "already 2471424 (4k) blocks long. Nothing to do!" (= 9,4 GB). **Oorzaak:** het commando was niet uitgevoerd. **Les:** altijd wachten op de prompt.
2. `sudo growpart /dev/sda1` gaf "must supply partition-number". **Oorzaak:** `growpart` verwacht schijf en partitienummer apart (`/dev/sda 1`). `resize2fs` werkt wel op de partitie zelf (`/dev/sda1`).
3. De prompt toonde nog `debian-base`: een gewijzigde hostname is pas zichtbaar na opnieuw inloggen of herstarten. Gecontroleerd via `/etc/hostname` en `/etc/network/interfaces`.

**Waarom twee stappen bij het vergroten:** `growpart` vergroot de partitie, `resize2fs` vergroot het ext4-bestandssysteem erin, zodat Debian de ruimte effectief kan gebruiken.

**Controles (door student bevestigd na herstart):**

| Controle | Verwacht | Status |
|---|---|---|
| `hostname` | `game01` | PASS |
| `ip -br a` | 10.20.27.193/16 op ens18 | PASS |
| `ping` naar .191 en .192 | antwoord van `edge01` en `media01` | PASS |
| `lsblk` / `df -h /` | `sda1` ≈ 12G, geen swap-partitie | PASS |
| `free -h` | swap 0B | PASS |

---

## Stand van zaken na dag 1

| VM | ID | IP | vCPU | RAM | Disk | Status |
|---|---|---|---:|---:|---:|---|
| `edge01` | 101 | 10.20.27.191/16 | 1 | 1,5 GiB | 10 GiB (met swap-partitie) | draait, getest |
| `media01` | 102 | 10.20.27.192/16 | 2 | 5,5 GiB | 28 GiB (geen swap) | draait, getest |
| `game01` | 103 | 10.20.27.193/16 | 2 | 3,5 GiB | 12 GiB (geen swap) | draait, getest |
| `debian-base` | 9000 | (10.20.27.194) | 1 | 1,5 GiB | 10 GiB | uit, te verwijderen |

Alle VM's: Debian 13, gateway en DNS 10.20.0.1, onderling bereikbaar, tijd gesynchroniseerd, root vergrendeld, enkel SSH (22) open.

---

## 2026-12-01 – SSH-toegang (stap 11, gestart)

**Wat:**

- persoonlijk account `student` met sudo aangemaakt op `edge01`;
- de publieke sleutel naar `edge01` gekopieerd.

**Inloggen:** wachtwoord-SSH blijft **aan**, zodat de docent kan inloggen. De student kan ook met wachtwoord inloggen.

---

## Openstaande taken na dag 1

- [x] basis-VM `9000` verwijderd (2026-12-02): de klonen zijn zelfstandig (Full Clone), dus de opslag komt vrij en er blijven precies drie VM's over ("geen onnodige VM's", §4.1)
- [ ] SSH-sleutel van `student` werkend krijgen op `edge01` (test MGT-01)
- [ ] account + sleutel `student` op `media01` en `game01`
- [ ] account + sleutel voor de teamgenoot op alle VM's
- [x] team: **duo**
- [x] toegang voor de docent: **inloggen met wachtwoord**

### Beslissing: SSH-aanmelding met wachtwoord voor iedereen (2026-12-01)

- **Context:** §6.1 vraagt SSH-sleutels voor beheer. De docent wil met een wachtwoord kunnen inloggen.
- **Overwogen:** (a) alleen sleutels, docent via Proxmox-console; (b) sleutels voor het team, wachtwoord alleen voor een account `docent` (`Match User`); (c) wachtwoord voor iedereen.
- **Gekozen:** (c), wachtwoord-SSH voor iedereen: de eenvoudigste aanpak, op vraag van de docent.
- **Risico:** wachtwoorden kunnen geraden of gebruteforcet worden, en zijn zwakker dan sleutels.
- **Compenserende maatregelen (in te stellen):**
  - `PermitRootLogin no`: nooit als root via SSH;
  - `MaxAuthTries 3`: weinig pogingen per verbinding;
  - sterke, unieke labowachtwoorden, nooit in Git of screenshots;
  - SSH in de host-firewall alleen toelaten vanaf het labnetwerk en Tailscale (`group:it-admins`);
  - persoonlijke accounts per teamlid en voor de docent (traceerbaar in `/var/log/auth.log`);
  - SSH-sleutels blijven daarnaast werken voor het team.
- **Te noteren als ADR** + als restrisico in het risicoregister.

### Beslissing: één gedeeld beheeraccount `student` (2026-12-02)

- **Context:** het team en de docent gebruiken één beheeraccount, `student`, met een wachtwoord. Er komen geen persoonlijke accounts.
- **Gevolg:** in `/var/log/auth.log` is niet te zien welke persoon een actie uitvoerde (geen individuele traceerbaarheid, Ch4 §18.4).
- **Compenserende maatregelen:** `PermitRootLogin no`, `MaxAuthTries 3`, sterk wachtwoord (niet in Git of screenshots), SSH enkel vanuit lab/Tailscale via de host-firewall, wijzigingen bijhouden in het wijzigingslogboek met de naam van wie het deed.
- **Opruimen:** het eerder aangemaakte testaccount `tibo` op `edge01` wordt verwijderd, zodat de configuratie op de drie VM's gelijk is.
- **Te noteren als ADR** + restrisico "gedeeld account" in het risicoregister.

---

## 2026-12-02 – SSH beveiligen (stap 12)

**Wat (per VM):** een apart bestand `/etc/ssh/sshd_config.d/10-pixelpeak.conf`:

```
PermitRootLogin no
PasswordAuthentication yes
MaxAuthTries 3
LoginGraceTime 30
AllowUsers student
```

Gecontroleerd met `sudo sshd -t` (geen fouten) en toegepast met `sudo systemctl reload ssh`. Getest in een tweede venster, met de eerste sessie open als vangnet.

**Waarom:**

- een apart bestand in `sshd_config.d/`: het origineel blijft ongewijzigd, de eigen wijzigingen staan samen en zijn makkelijk terug te draaien;
- `PermitRootLogin no`: geen root via SSH;
- `MaxAuthTries 3` en `LoginGraceTime 30`: bemoeilijken het raden van wachtwoorden;
- `AllowUsers student`: alleen het beheeraccount mag via SSH binnen (least privilege);
- `PasswordAuthentication yes`: bewuste keuze, zie de beslissing hierboven;
- op alle drie de VM's: elke VM met SSH is een mogelijke ingang (zwakste schakel), en zo is de configuratie consistent.

**Tests `edge01` (vanaf de laptop):**

| Test | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| MGT-01 (beheer) | `ssh student@10.20.27.191` | inloggen lukt | ingelogd, prompt `student@edge01` | PASS |
| SEC (root geweigerd) | `ssh root@10.20.27.191` | geweigerd | `Permission denied, please try again.` | PASS |

SSH vraagt bij root toch een wachtwoord: bewust, zodat het niet verraadt of een account bestaat of geblokkeerd is.

**Bewijs in het logboek** (`sudo journalctl -u ssh --since "10 minutes ago" | grep -i root`):

```
Dec 02 08:44:30 edge01 sshd-session[755]: User root from 10.21.2.100 not allowed because not listed in AllowUsers
Dec 02 08:44:31 edge01 sshd-session[755]: Failed none for invalid user root from 10.21.2.100 port 39934 ssh2
Dec 02 08:44:37 edge01 sshd-session[755]: Connection reset by invalid user root 10.21.2.100 port 39934 [preauth]
```

→ root wordt geweigerd op basis van `AllowUsers`, nog voor een wachtwoordcontrole.

**Belangrijke vaststelling:** de beheerlaptop heeft IP **10.21.2.100**, dus buiten het labnetwerk `10.20.0.0/16`. Het SSH-verkeer loopt via de gateway 10.20.0.1. **Gevolg voor de firewall:** de toegelaten SSH-bronnen moeten ook het netwerk van de laptop omvatten (10.21.x.x), anders sluit het team zichzelf buiten. Na te gaan: krijgt de laptop dit adres via DHCP (kan veranderen)?

**Verklaring (2026-12-02):** de laptop werkt van thuis via de school-VPN **NetBird** (adapter `wt0`, WireGuard-gebaseerd), met VPN-adres **100.78.97.64/16**. De VM ziet als bron toch **10.21.2.100**: een NetBird-routerpunt op school vervangt het bronadres via NAT (*masquerade*).

```
laptop (100.78.97.64) --NetBird--> routerpunt school --NAT--> 10.21.2.100 --> VM's 10.20.27.19x
```

**Gevolgen:**

- 10.21.2.100 is vermoedelijk het routerpunt, niet de laptop: **alle VPN-gebruikers** (ook andere studenten) komen vermoedelijk met dit bronadres binnen. Een IP-filter kan dus niet "alleen ons team" afdwingen. De echte controle voor SSH blijft account + wachtwoord + `MaxAuthTries` + `AllowUsers` (netwerkbereikbaarheid ≠ identiteit, Ch10 §3; NAT is geen beveiliging, Ch3 §8.4).
- **Firewall:** SSH toelaten vanaf labnetwerk `10.20.0.0/16` + school-VPN `10.21.2.100` (of `10.21.0.0/16` als het adres wisselt; te controleren in de logs) + later Tailscale.
- **Vangnet:** de Proxmox-console werkt los van het netwerk van de VM. Een foute firewallregel sluit het team dus nooit volledig buiten.
- **Risico voor later:** NetBird (100.78.0.0/16) en Tailscale (100.64.0.0/10) gebruiken overlappende CGNAT-adresruimte. Als beide op dezelfde laptop draaien en er verbindingsproblemen opduiken, eerst de routes controleren (`route print`).

### `media01` (.192)

**Probleem:** het bestand werd eerst aangemaakt in `/etc/ssh/ssh_config.d/` (de configuratie van de SSH-**client**) in plaats van `/etc/ssh/sshd_config.d/` (de **server**, d = daemon). Root werd toch geweigerd, maar het logboek toonde `Failed password for root`: de weigering kwam alleen van de vergrendelde root, niet van de eigen instellingen. **Les:** niet alleen kijken *of* iets geweigerd wordt, maar in het logboek controleren *waarom*.

**Oplossing:** het foute bestand verwijderd, het juiste aangemaakt in `sshd_config.d/`, `sshd -t` + `reload`.

**Bewijs na herstel** (`journalctl -u ssh`):

```
User root from 10.21.2.100 not allowed because not listed in AllowUsers
Failed none for invalid user root from 10.21.2.100 port 1040 ssh2
Failed password for invalid user root from 10.21.2.100 port 1040 ssh2
error: maximum authentication attempts exceeded for invalid user root from 10.21.2.100 port 1040 ssh2 [preauth]
Disconnecting invalid user root 10.21.2.100 port 1040: Too many authentication failures [preauth]
```

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| root via SSH | geweigerd door `AllowUsers` | `not allowed because not listed in AllowUsers` | PASS |
| te veel pogingen | verbinding verbroken | `maximum authentication attempts exceeded` (`MaxAuthTries 3`) | PASS |
| `student` via SSH | inloggen lukt | ingelogd | PASS |

De laptop probeert eerst automatisch een SSH-sleutel, en dat telt ook als poging. Zo is het maximum snel bereikt.

### `game01` (.193)

**Wat:** hetzelfde bestand `/etc/ssh/sshd_config.d/10-pixelpeak.conf`, `sshd -t` + `reload`.

**Waarneming:** `journalctl -u ssh --since "5 minutes ago" | grep -i root` gaf geen resultaat. **Oorzaak:** in die periode was er geen root-poging gelogd. Een herstart was niet nodig (`reload` past de instellingen toe). De actieve configuratie is daarom rechtstreeks gecontroleerd met `sshd -T`.

**Bewijs** (`sudo sshd -T | grep -i -E 'permitrootlogin|maxauthtries|allowusers'`):

```
maxauthtries 3
permitrootlogin no
allowusers student
```

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| actieve SSH-configuratie | root uit, max. 3 pogingen, alleen `student` | zie output hierboven | PASS |
| root via SSH (na een echte poging vanaf de laptop) | geweigerd door `AllowUsers` | `User root from 10.21.2.100 not allowed because not listed in AllowUsers` | PASS |
| te veel pogingen | verbinding verbroken | `maximum authentication attempts exceeded … Too many authentication failures` | PASS |

Logboek na de root-poging (`journalctl -u ssh --since "5 minutes ago" | grep -i root`):

```
Dec 02 19:15:52 game01 sshd-session[805]: User root from 10.21.2.100 not allowed because not listed in AllowUsers
Dec 02 19:15:55 game01 sshd-session[805]: Failed password for invalid user root from 10.21.2.100 port 45490 ssh2
Dec 02 19:16:01 game01 sshd-session[805]: error: maximum authentication attempts exceeded for invalid user root from 10.21.2.100 port 45490 ssh2 [preauth]
Dec 02 19:16:01 game01 sshd-session[805]: Disconnecting invalid user root 10.21.2.100 port 45490: Too many authentication failures [preauth]
```

**Les:** `sshd -T` toont de configuratie die SSH werkelijk gebruikt. Dat is een sterker bewijs dan een lege of ontbrekende logregel.

**Resultaat stap 12:** SSH is op alle drie de VM's beveiligd (root uit, `AllowUsers student`, `MaxAuthTries 3`, wachtwoord toegelaten volgens de teambeslissing).

---

## 2026-12-02 – Ontwerpkeuze: host-firewall met nftables (stap 13)

**Context:** alle VM's zitten op hetzelfde open labnetwerk (andere groepen, VPN-gebruikers). Er zijn geen VLAN's of routers ertussen, dus de host-firewall op elke VM is de grens (§6.3: Guest/Staff geen toegang tot interne en managementzones, alleen `edge01` naar de webbackends, deny by omission). De cursus schrijft geen specifiek Linux-programma voor, wel de principes: default deny en regelmatrix (Ch3 §10), stateful filtering (Ch3 §8.2), logging als bewijs (Ch3 §11.4), afgedwongen segmentatie (Ch3 §6.5).

**Overwogen:**

| Tool | Beslissing |
|---|---|
| **nftables** | **gekozen** |
| iptables | verworpen: verouderd, op Debian 13 een vertaallaag bovenop nftables, IPv6 apart |
| ufw | verworpen: niet standaard op Debian, minder controle, regels minder zichtbaar voor documentatie |
| firewalld | verworpen: gebruikelijk op Red Hat, zwaarder |

**Waarom nftables:**

- standaardfirewall van Debian (sinds Debian 10): niets extra (§6.1, alleen noodzakelijke software);
- één leesbaar bestand dat de regelmatrix weerspiegelt;
- IPv4 en IPv6 samen (`table inet`), zodat IPv6 geen achterdeur wordt;
- werkt naast Docker en Tailscale, die op Debian 13 ook nftables gebruiken.

**Ontwerpregels:**

- eigen tabel `inet pp_host`, **niet** `flush ruleset`: Docker- en Tailscale-regels blijven bestaan;
- `policy drop` op input (deny by omission);
- stateful: `established,related` toelaten, `invalid` weigeren;
- loopback en ICMP/ICMPv6 toegelaten (testen, IPv6-buurontdekking);
- SSH (22) alleen vanuit labnetwerk `10.20.0.0/16` en school-VPN `10.21.0.0/16`;
- geweigerd verkeer beperkt loggen met prefix `pp-drop` (bewijs voor negatieve tests);
- later per VM alleen de poorten openen die de dienst nodig heeft.

**Bekend aandachtspunt:** poorten die Docker publiceert, gaan via de forward-chain en omzeilen de input-regels. Dat wordt apart afgeschermd (`DOCKER-USER`) zodra Docker draait.

**Vangnet:** de Proxmox-console werkt los van het netwerk van de VM. Bij uitsluiting: `sudo systemctl stop nftables`.

### `edge01` (.191): eerste versie

**Waarneming:** nftables stond al standaard geïnstalleerd (1.1.3-1). Bestand `/etc/nftables.conf` geschreven, gecontroleerd (`nft -c -f`) en geactiveerd (`systemctl enable --now nftables`).

`nft list table inet pp_host` toonde `tcp dport 22 ip saddr { 10.20.0.0/15 } accept`: nftables voegde de twee aangrenzende netwerken 10.20.0.0/16 en 10.21.0.0/16 automatisch samen tot één /15 (10.20.0.0 – 10.21.255.255). Functioneel identiek (*summarization*).

**Tests:**

| # | Test | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| 1 | SSH vanaf de laptop (`ssh student@10.20.27.191`) | lukt | ingelogd | PASS |
| 2 | ping vanaf `media01` | antwoord | 3/3, ~1,7 ms | PASS |
| 3 | testserver op TCP 8000, `Test-NetConnection 10.20.27.191 -Port 8000` vanaf laptop | geblokkeerd | `TcpTestSucceeded : False` (ping wel OK; bronadres laptop 100.78.97.64 via `wt0`) | PASS |
| 4 | logregel met `DPT=8000` | aanwezig | **niet aanwezig** | FAIL → zie onder |

**Probleem (test 4): logruis.** Het kernellogboek stond vol met:

```
pp-drop IN=ens18 … SRC=10.20.0.1 DST=255.255.255.255 … PROTO=UDP … DPT=10001
```

De gateway 10.20.0.1 stuurt elke ±10 s een UDP-broadcast op poort 10001 (ontdekkingsprotocol van een netwerktoestel). Ook een NetBIOS-pakket van de laptop (`DPT=137`) werd gelogd. Die pakketten werden terecht geweigerd, maar de log-limiet (5/minuut, burst 5) werd volledig opgebruikt door deze ruis. De poging op poort 8000 werd wel **geblokkeerd** (test 3), maar niet **gelogd**.

**Oplossing:** vóór de logregel `meta pkttype { broadcast, multicast } drop` toegevoegd: broadcast- en multicastruis wordt stil geweigerd, zodat het logboek alleen relevante geweigerde pogingen toont (Ch1 §6.11 bewijs zonder ruis; Ch3 §13.1 logcontext). Daarna test 3 en 4 herhaald.

### `edge01`: tweede versie (met ruisfilter), hertest

`sudo nft -c -f /etc/nftables.conf` + `sudo systemctl reload nftables`.

| # | Test | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| 3 | TCP 8000 vanaf de laptop | geblokkeerd | `TcpTestSucceeded : False` | PASS |
| 4 | logregel met `DPT=8000` | aanwezig | aanwezig (zie hieronder) | PASS |

```
Dec 02 19:28:52 edge01 kernel: pp-drop IN=ens18 … SRC=10.21.2.100 DST=10.20.27.191 … PROTO=TCP SPT=30864 DPT=8000 … SYN URGP=0
Dec 02 19:28:53 edge01 kernel: pp-drop … DPT=8000 … SYN
Dec 02 19:28:55 edge01 kernel: pp-drop … DPT=8000 … SYN
Dec 02 19:28:59 edge01 kernel: pp-drop … DPT=8000 … SYN
Dec 02 19:29:07 edge01 kernel: pp-drop … DPT=8000 … SYN
```

Vijf SYN-pogingen met verdubbelende tussentijd (1, 2, 4, 8 s): de laptop herhaalt de verbindingspoging (TCP-retransmission). Elke poging is geweigerd en gelogd.

**Conclusie `edge01`:** standaard alles dicht, SSH alleen vanuit lab en school-VPN, geweigerde pogingen zichtbaar in het logboek. Eerste invulling van SEC-01/SEC-02 (negatief) en MGT-01 (positief) op netwerkniveau.

### `media01` (.192)

Hetzelfde `/etc/nftables.conf` (tweede versie, met ruisfilter), `nft -c -f`, `systemctl enable --now nftables`. Op dit moment identiek aan `edge01`: er draait nog geen dienst, dus alleen SSH open.

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| SSH vanaf de laptop | lukt | ingelogd | PASS |
| TCP 8000 vanaf de laptop | geblokkeerd + gelogd | `pp-drop … SRC=10.21.2.100 DST=10.20.27.192 … PROTO=TCP … DPT=8000 … SYN` (5 pogingen, 19:32:24 – 19:32:39) | PASS |

### `game01` (.193)

Zelfde configuratie en werkwijze.

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| SSH vanaf de laptop | lukt | ingelogd | PASS |
| TCP 8000 vanaf de laptop | geblokkeerd + gelogd | `pp-drop … SRC=10.21.2.100 DST=10.20.27.193 … PROTO=TCP … DPT=8000 … SYN` (5 pogingen, 19:37:43 – 19:37:58) | PASS |

### Persistentietest na herstart (`media01`)

`media01` herstart (`sudo reboot`), daarna `sudo nft list table inet pp_host`: alle regels zijn automatisch terug actief (`policy drop`, SSH alleen 10.20.0.0/15, ruisfilter, logregel).

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| firewall actief na herstart | dezelfde regels zonder handmatige actie | identieke tabel `inet pp_host` | PASS |

**Waarom belangrijk:** dankzij `systemctl enable nftables` laadt de firewall bij elke opstart `/etc/nftables.conf`. Een herstart laat de VM dus nooit onbeschermd achter (reproduceerbaar, §6.1).

**Resultaat stap 13:** host-firewall actief op alle drie de VM's (standaard weigeren, SSH alleen vanuit 10.20.0.0/16 en 10.21.0.0/16, ruis stil weigeren, overige pogingen gelogd). Met stap 12 (SSH) is **mijlpaal 4 (beheer en baselinebeveiliging)** afgerond.

---

## 2026-12-02 – Docker Engine + Compose installeren (stap 14)

**Methode (reproduceerbaar, §6.2):** officiële Docker-repository voor Debian.

```bash
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
# /etc/apt/sources.list.d/docker.sources (deb822): URIs https://download.docker.com/linux/debian, Suites trixie, Components stable, Signed-By docker.asc
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

**Waarom de officiële repository en niet `docker.io` van Debian:** recentere versie, Compose v2-plugin (`docker compose`) samen met de engine getest, en gedocumenteerde methode. De pakketten worden gecontroleerd met de GPG-sleutel van Docker.

**Waarom geen `student` in de groep `docker`:** lid van `docker` is in de praktijk root. Docker-commando's lopen via `sudo` (bewuste beheeractie, least privilege).

### `edge01`: controles

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `docker --version` | versie | Docker version 29.10.1, build c48360f | PASS |
| `docker compose version` | Compose v2-plugin | Docker Compose version v5.8.1 | PASS |
| `sudo docker run --rm hello-world` | "Hello from Docker!" | image gedownload, bericht getoond | PASS |
| `sudo ss -tulpn` (inventaris **na** installatie) | alleen TCP 22 | `0.0.0.0:22` en `[::]:22` (sshd), verder niets | PASS |

**Opmerkingen:**

- "Compose v2" in de opdracht = de plugin-generatie (`docker compose`), tegenover de oude Python-versie `docker-compose` (v1). Het pluginversienummer is intussen doorgeteld tot 5.x: voldoet.
- `hello-world:latest` is alleen een eenmalige test (`--rm`). De regel "geen `latest`" geldt voor de diensten in `compose.yml`.

### Incident: herstart van nftables wist de firewallregels van Docker

**Symptoom:** na `sudo systemctl restart nftables` toonde `sudo nft list tables` alleen nog `inet pp_host` en `ip raw`. De Docker-tabellen `ip nat`, `ip filter`, `ip6 nat` en `ip6 filter` waren verdwenen. `hello-world` werkte nog (image lokaal, geen netwerk nodig), waardoor het probleem bijna onopgemerkt bleef.

**Verwacht:** de eigen configuratie verwijdert alleen `inet pp_host`, dus de regels van Docker blijven bestaan.

**Oorzaak:** de Debian-dienst `nftables.service` voert bij het **stoppen** `ExecStop=/usr/sbin/nft flush ruleset` uit. Een `restart` = stop + start, en wist dus **alle** regels, ook die van Docker (en later Tailscale).

**Impact (indien niet opgelost):** na elke herstart van de firewall (bv. na een nieuwe regel) verliezen containers hun NAT (geen internet) en hun gepubliceerde poorten (Traefik, Minecraft onbereikbaar), tot Docker herstart wordt. Bij een gewone opstart van de VM gaat het wel goed (eerst nftables, dan Docker).

**Oplossing:** systemd-drop-in `/etc/systemd/system/nftables.service.d/override.conf`:

```
[Service]
ExecStop=
ExecStop=/usr/sbin/nft delete table inet pp_host
```

Daarna `systemctl daemon-reload` en `systemctl restart docker` om de regels van Docker terug te zetten. Een drop-in laat het originele dienstbestand ongemoeid en overleeft updates.

**Postcheck `edge01`:**

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `systemctl cat nftables` | drop-in actief | `override.conf` met lege `ExecStop=` + `ExecStop=/usr/sbin/nft delete table inet pp_host` | PASS |
| `restart docker` + `nft list tables` | Docker-tabellen terug | `ip raw`, `ip nat`, `ip filter`, `ip6 nat`, `ip6 filter` + `inet pp_host` | PASS |
| `restart nftables` + `nft list tables` | Docker-tabellen **blijven** | alle tabellen nog aanwezig, `inet pp_host` opnieuw geladen | PASS |
| `docker run --rm busybox:1.37 ping -c 3 deb.debian.org` | container heeft internet (NAT) | 3/3 ontvangen, ~8,5 ms | PASS |

**Preventie:** dezelfde drop-in op `media01` en `game01`, mee in het installatie-runbook. Kandidaat voor het verplichte incidentrapport (§6.12).

### `media01`: Docker + drop-in in één keer

Docker-installatie (zelfde methode) en de nftables-drop-in meteen samen uitgevoerd, zodat het incident hier niet kan optreden.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| versies | zelfde als `edge01` | Docker 29.10.1, Compose v5.8.1 | PASS |
| `restart nftables` + `nft list tables` | Docker-tabellen blijven | `ip nat`, `ip filter`, `ip6 nat`, `ip6 filter`, `inet pp_host` | PASS |
| `busybox:1.37 ping -c 3 deb.debian.org` | internet vanuit container | 3/3, ~8,5 ms | PASS |
| `sudo ss -tulpn` (na installatie) | alleen TCP 22 | alleen sshd op 22 | PASS |

Testimage `busybox:1.37` daarna verwijderd. (`hello-world` gaf "No such image": nooit gedownload op `media01`, onschuldig.)

### `game01`: Docker + drop-in in één keer

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| versies | zelfde als `edge01` | Docker 29.10.1, Compose v5.8.1 | PASS |
| `restart nftables` + `nft list tables` | Docker-tabellen blijven | `ip nat`, `ip filter`, `ip6 nat`, `ip6 filter`, `inet pp_host` | PASS |
| `busybox:1.37 ping -c 3 deb.debian.org` | internet vanuit container | 3/3, ~8,7 ms | PASS |
| `sudo ss -tulpn` (na installatie) | alleen TCP 22 | alleen sshd op 22 | PASS |

Testimage `busybox:1.37` verwijderd.

**Resultaat stap 14:** Docker Engine 29.10.1 en Compose v5.8.1 op alle drie de VM's, geïnstalleerd via de officiële repository, getest, samenwerking met de host-firewall verzekerd (drop-in), listenerinventaris na installatie: alleen SSH.

---

## Stand van zaken na dag 2 (2026-12-02)

| VM | IP | SSH beveiligd | Firewall | Docker + Compose |
|---|---|---|---|---|
| `edge01` | .191 | ✅ | ✅ | ✅ |
| `media01` | .192 | ✅ | ✅ (herstart getest) | ✅ |
| `game01` | .193 | ✅ | ✅ | ✅ |

Mijlpalen 2 (VM- en netwerkbasis) en 4 (beheer en baselinebeveiliging) afgerond. Eerste incident gevonden, opgelost en gedocumenteerd (nftables `flush ruleset` vs. Docker).

**Volgende (dag 3):** Tailscale op de drie VM's + policy (persoon A); Traefik + DNS op `edge01` en uitnodigingspagina op `media01` (persoon B).

---

## 2026-12-03 – Planning bijgestuurd

- De deadline is één week vervroegd (± 2026-12-08, exacte datum te bevestigen).
- De teamgenoot is voorlopig niet beschikbaar: Tibo werkt alleen verder.
- **Werkwijze:** "traag en goed": liever iets minder scope dan snel en slordig. Scope bespreken met de docent (duo + vervroegde deadline): eerst de verplichte kern (Tailscale, Minecraft, Traefik, Jellyfin, Authentik, forward auth, tests), daarna de vereenvoudigingen (eenvoudige statische kaart, korte padanalyse).

---

## 2026-12-03 – Tailscale, stap 1: tailnet aangemaakt

**Wat:** via login.tailscale.com een tailnet aangemaakt met een GitHub-account.

| Gegeven | Waarde |
|---|---|
| Tailnet | `<tailnet>` |
| Beheeraccount | `<beheerder>@github` |
| Plan | Free (tags, grants en policytests inbegrepen) |

**Waarom Tailscale:** externe gebruikers (thuiswerkers, playtesters) bereiken de diensten via een versleuteld privénetwerk, zonder iets op het internet open te zetten (§6.4). Lid zijn van het tailnet geeft nog geen rechten: de policy bepaalt wie wat mag (§6.3).

**Beheer (§6.4):** één beheerder (dit account). Nog aan te duiden: een reservebeheerder (teamgenoot) en hoe nodes, testtoestellen en tijdelijke rechten na de opdracht verwijderd worden.

---

## 2026-12-03 – Tailscale, stap 2–3: policy

**Vaststelling (standaardpolicy):** `"grants": [{"src": ["*"], "dst": ["*"], "ip": ["*"]}]` = iedereen naar alles op elke poort, plus een `ssh`-sectie (Tailscale SSH, check mode). Dat strijdt met §6.3 ("lidmaatschap van het tailnet betekent niet automatisch toegang tot alle nodes of poorten"): de standaard-policyvalkuil uit Ch6 §5.2.

**Nieuwe policy (JSON editor, volledig vervangen):**

```json
{
  "groups": {
    "group:it-admins": ["<beheerder>@github"],
    "group:minecraft": []
  },
  "tagOwners": {
    "tag:edge":  ["group:it-admins"],
    "tag:media": ["group:it-admins"],
    "tag:game":  ["group:it-admins"]
  },
  "grants": [
    {"src": ["autogroup:member"], "dst": ["tag:edge"], "ip": ["tcp:80", "tcp:53", "udp:53"]},
    {"src": ["group:minecraft"],  "dst": ["tag:game"], "ip": ["tcp:25565"]},
    {"src": ["group:it-admins"],  "dst": ["tag:edge", "tag:media", "tag:game"], "ip": ["tcp:22"]}
  ],
  "tests": [
    {
      "src":    "<beheerder>@github",
      "accept": ["tag:edge:80", "tag:edge:53", "tag:edge:22", "tag:media:22", "tag:game:22"],
      "deny":   ["tag:media:8096", "tag:media:9000", "tag:game:25565", "tag:game:25575"]
    }
  ]
}
```

**Ontwerpkeuzes:**

| Keuze | Waarom |
|---|---|
| tags voor servers, groepen voor mensen | tags horen bij nodes, niet bij gebruikers (§6.4); servers blijven werken als iemand vertrekt |
| `tagOwners` = alleen `group:it-admins` | niemand anders kan een toestel als server vermommen (Ch6 §7.4) |
| iedereen → `tag:edge` 80/53 | netwerktoegang tot Traefik en DNS; Authentik beslist over applicatierechten (§6.4-tabel) |
| `group:minecraft` → `tag:game` 25565 | de enige functionele gebruikersregel (§6.4). Groep start leeg, playtesters pas na goedkeuring |
| `group:it-admins` → 22 | beheer via gewone OpenSSH over het tailnet |
| geen `ssh`-sectie | geen Tailscale SSH: SSH blijft beveiligd met Linux-accounts (§6.4) |
| geen subnetroutes, geen exit node | geen brede toegang tot het groepsblok of het labnetwerk (§6.4) |
| `tests` | Tailscale weigert een policy op te slaan als een test faalt: regressiebeveiliging (Ch6 §10) |

**Betekenis van de tests (beheerder = IT, geen playtester):** web/DNS op `edge01` en SSH naar alle drie toegelaten; Jellyfin 8096 en Authentik 9000 op `media01` nooit rechtstreeks (PRX-02/03); Minecraft 25565 geweigerd (een admin krijgt niet automatisch alles); RCON 25575 altijd dicht (MC-02).

**Resultaat:** policy bewaard. De tests zijn bij het opslaan automatisch geslaagd: anders weigert Tailscale het opslaan.

**Beperking:** policytests bewijzen wat de policy toelaat, niet dat de dienst werkt. Runtime-tests volgen zodra de nodes en diensten er zijn (Ch6 §10.4).

**Controle:** *Preview changes* toont de bewaarde en de bewerkte versie identiek (niets meer open). *Preview rules* voor de beheerder toont `tag:edge:22`, `tag:media:22`, `tag:game:22` via `group:it-admins`; geen `tag:game:25565`, geen 8096/9000, geen `*`.

---

## 2026-12-03 – Tailscale, stap 4: installatie op `edge01`

**Methode (reproduceerbaar, zoals Docker):** officiële Tailscale-repository voor Debian trixie.

```bash
curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg > /dev/null
curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list | sudo tee /etc/apt/sources.list.d/tailscale.list
sudo apt update
sudo apt install -y tailscale
```

De repositoryregel: `deb [signed-by=/usr/share/keyrings/tailscale-archive-keyring.gpg] https://pkgs.tailscale.com/stable/debian trixie main` (alleen stabiele versies, gecontroleerd met de Tailscale-sleutel).

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale version` | versie | 1.106.3 | PASS |
| `systemctl status tailscaled` | active, enabled | active (running), enabled, status "Needs login" | PASS |

Nog niet verbonden met het tailnet (`tailscale up` volgt na de firewallaanpassing).

## 2026-12-03 – Tailscale, stap 5: firewall van `edge01` voorbereid op Tailscale

**Wat:** twee regels toegevoegd aan `inet pp_host` (in `/etc/nftables.conf`), vóór de broadcast-drop:

```
udp dport 41641 accept                      # WireGuard-verkeer van Tailscale (rechtstreekse verbindingen)
iifname "tailscale0" tcp dport 22 accept    # SSH via Tailscale
```

**Waarom:**
- Verkeer via het tailnet komt binnen op de interface `tailscale0` met bronadressen in 100.64.0.0/10. De bestaande SSH-regel laat alleen 10.20.0.0/15 toe, dus zonder deze regel zou `policy drop` SSH via Tailscale weigeren.
- Er zijn twee lagen: de Tailscale-policy beslist **wie** (alleen `group:it-admins` op tcp:22), de host-firewall beslist **welke poorten** op `tailscale0` open staan. Dat is *defense in depth* (Ch3 §4).
- UDP 41641 maakt rechtstreekse verbindingen mogelijk. Zonder die regel valt Tailscale terug op een DERP-relay: trager, maar het werkt nog.
- TCP 80 en 53 blijven dicht tot Traefik en DNS draaien (*default deny*, Ch3 §10.2).

**Toegepast met:** `nft -c -f` (syntaxcontrole) → `systemctl reload nftables` → `nft list table inet pp_host`.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| syntaxcontrole `nft -c` | geen fouten | geen output | PASS |
| regels actief | 41641/udp en `tailscale0` tcp 22 zichtbaar, policy drop | beide regels zichtbaar vóór de broadcast-drop, policy drop | PASS |
| bestaande SSH-sessie | blijft werken | blijft werken (reload, geen flush) | PASS |

## 2026-12-03 – Tailscale, stap 6: `edge01` in het tailnet

**Commando:** `sudo tailscale up --hostname=edge01 --advertise-tags=tag:edge --accept-dns=false`, goedgekeurd via de interactieve loginlink van de beheerder. De link zelf is niet bewaard, want het is een geheim (§10).

| Optie | Waarom |
|---|---|
| `--hostname=edge01` | dezelfde naam als de VM, herkenbaar in de console |
| `--advertise-tags=tag:edge` | de grants werken op tags. Een getagde node hangt niet aan een persoonlijke account en zijn sleutel vervalt niet. Toegestaan omdat de beheerder in `group:it-admins` zit (tag-owner, Ch6 §7.4) |
| `--accept-dns=false` | `edge01` blijft 10.20.0.1 gebruiken. Later wordt `edge01` zelf de DNS-server voor Split DNS (Ch6 §15) |

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale ip -4` | adres in 100.64.0.0/10 | 100.79.247.2 | PASS |
| `tailscale status` | `edge01` zichtbaar | `edge01`, MagicDNS-naam `edge01.<tailnet>.ts.net` | PASS |
| tag op de node: `tailscale status --json \| grep -A2 '"Tags"'` | `tag:edge` | `"Tags": ["tag:edge"]` | PASS |

Opmerking: NetBird op de laptop gebruikt 100.78.0.0/16. Dit adres (100.79.x) overlapt daar niet mee, maar andere tailnetnodes kunnen wel een 100.78.x-adres krijgen. Om op te volgen wanneer de laptop in het tailnet komt.

## 2026-12-03 – Tailscale, stap 7: installatie + firewall op `media01`

**Wat:** dezelfde werkwijze als `edge01` (stap 4 en 5): de officiële Tailscale-repository en dezelfde twee nftables-regels (`udp dport 41641 accept`, `iifname "tailscale0" tcp dport 22 accept`).

**Waarom alleen poort 22 via `tailscale0`:** volgens de policy mag niemand rechtstreeks naar `media01` op Jellyfin (8096) of Authentik (9000). Dat verkeer moet via `edge01`/Traefik. De host-firewall volgt hetzelfde principe (defense in depth, Ch3 §4).

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale version` | versie | 1.106.3 | PASS |
| `systemctl is-active tailscaled` | active | active | PASS |
| `nft -c` + reload | geen fouten | geen output | PASS |
| `nft list table inet pp_host` | 41641/udp en `tailscale0` tcp 22, policy drop | zoals verwacht | PASS |

## 2026-12-03 – Tailscale, stap 8: `media01` in het tailnet

**Commando:** `sudo tailscale up --hostname=media01 --advertise-tags=tag:media --accept-dns=false`, goedgekeurd via de loginlink van de beheerder (de link is niet bewaard).

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale ip -4` | adres in 100.64.0.0/10 | 100.95.194.38 | PASS |
| tag op de node | `tag:media` | `"Tags": ["tag:media"]` | PASS |
| `tailscale status` | `media01` zichtbaar | alleen `media01` (`media01.<tailnet>.ts.net`), `edge01` **niet** zichtbaar | PASS (zie hieronder) |

**Vaststelling: `edge01` en `media01` zien elkaar niet in het tailnet.** Dat is correct gedrag. Een node krijgt alleen de peers te zien waarmee hij volgens de policy mag communiceren, in één van beide richtingen. De policy bevat geen grant tussen `tag:edge` en `tag:media` (alleen `group:it-admins` → tags). Dit is *least privilege* en *default deny* (Ch3 §10.2): servers kunnen elkaar via het tailnet niet bereiken. Traefik op `edge01` bereikt de backends op `media01` later via het labnetwerk (10.20.27.192), niet via Tailscale.

## 2026-12-03 – Tailscale, stap 9: `game01` (installatie, firewall, tailnet)

**Wat:** dezelfde werkwijze als `media01`. De officiële repository, dezelfde twee nftables-regels, daarna `sudo tailscale up --hostname=game01 --advertise-tags=tag:game --accept-dns=false`.

**Bewuste keuze:** TCP 25565 (Minecraft) is **nog niet** open. Die poort gaat pas open wanneer de Minecraft-server draait, zodat elke open poort verklaarbaar blijft (*default deny*, Ch3 §10.2).

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale version` | versie | 1.106.3 | PASS |
| `nft list table inet pp_host` | 41641/udp en `tailscale0` tcp 22, policy drop | zoals verwacht | PASS |
| `tailscale ip -4` | adres in 100.64.0.0/10 | 100.84.147.116 | PASS |
| tag op de node | `tag:game` | `"Tags": ["tag:game"]` | PASS |
| `tailscale status` | alleen `game01` (geen grant tussen servertags) | alleen `game01` (`game01.<tailnet>.ts.net`) | PASS |

**Overzicht van de tailnetadressen:**

| VM | LAN | Tailscale | MagicDNS | Tag |
|---|---|---|---|---|
| `edge01` | 10.20.27.191 | 100.79.247.2 | `edge01.<tailnet>.ts.net` | `tag:edge` |
| `media01` | 10.20.27.192 | 100.95.194.38 | `media01.<tailnet>.ts.net` | `tag:media` |
| `game01` | 10.20.27.193 | 100.84.147.116 | `game01.<tailnet>.ts.net` | `tag:game` |

Geen van deze adressen valt in 100.78.0.0/16 (NetBird op de laptop), dus er is voorlopig geen adresconflict.

## 2026-12-03 – Tailscale, stap 10: laptop van de beheerder in het tailnet

**Wat:** Tailscale voor Windows geïnstalleerd op de laptop en ingelogd met het beheerdersaccount (`<beheerder>@github`). **Geen tag**: dit is een persoonlijk gebruikerstoestel, dus de rechten volgen uit `group:it-admins` en `autogroup:member`.

**Waarom:** de policy moet getest worden vanaf een gebruikerstoestel. De servers zelf kunnen dat niet, want ze zien elkaar niet (stap 8).

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale ip -4` | adres in 100.64.0.0/10, buiten 100.78.0.0/16 (NetBird) | 100.94.52.111 | PASS |
| `tailscale status` | laptop + de drie servers zichtbaar | `laptop-van-tibo` (eigenaar: beheerder) + `edge01`, `game01`, `media01` als `tagged-devices` | PASS |

**Vaststelling:** de laptop ziet alle drie de servers, omdat `group:it-admins` naar elk van hen een grant heeft (tcp:22). De servers staan als `tagged-devices`: ze zijn eigendom van hun tag en niet van een persoon (Ch6 §7.4). NetBird blijft tegelijk actief.

**Op te ruimen na de opdracht:** Tailscale op de laptop uitloggen en verwijderen.

## 2026-12-03 – Tailscale, stap 11: test SSH via Tailscale (positief)

**Wat:** vanaf de laptop van de beheerder SSH naar elke VM via het Tailscale-adres. Eenmaal ingelogd: `hostname` en `echo $SSH_CONNECTION` (formaat: bron-IP, bronpoort, doel-IP, doelpoort).

**Waarom:** dit bewijst de volledige keten. De Tailscale-policy laat de beheerder toe (`group:it-admins` → tcp:22) **en** de host-firewall laat `iifname "tailscale0" tcp dport 22` toe. Beide lagen moeten toelaten (defense in depth, Ch3 §4).

| Doel | `hostname` | `$SSH_CONNECTION` | Status |
|---|---|---|---|
| `ssh student@100.79.247.2` | edge01 | `100.94.52.111 39678 100.79.247.2 22` | PASS |
| `ssh student@100.95.194.38` | media01 | `100.94.52.111 48180 100.95.194.38 22` | PASS |
| `ssh student@100.84.147.116` | game01 | `100.94.52.111 45890 100.84.147.116 22` | PASS |

**Bewijs dat het via Tailscale liep:** de bron is telkens het Tailscale-adres van de laptop (100.94.52.111) en niet het NetBird/NAT-adres 10.21.2.100. Het doel is het Tailscale-adres van de VM.

**Negatieve tests (bv. `tag:media:8096`, `tag:game:25565`):** worden uitgevoerd zodra de diensten draaien. Nu luistert er nog niets op die poorten, waardoor een geweigerde verbinding nog niets bewijst over de policy. De policy-tests in de Tailscale-console dekken de regels intussen al af (stap 2–3).

## 2026-12-03 – Minecraft, stap 1: nulmeting resources

**Wat:** `free -h`, `df -h /` en `nproc` vóór de installatie van de diensten.
**Waarom:** het "vóór"-beeld voor de monitoring tijdens de Jellyfin- en Minecraft-tests (§4.1), en een controle van het resourcebudget (§5.1, PVE-01).

| VM | RAM totaal / beschikbaar | Disk `/` (grootte / vrij) | `nproc` | Verwacht vCPU | Status |
|---|---|---|---:|---:|---|
| `media01` | 5,3 Gi / 4,9 Gi | 28G / 25G | **1** | 2 | **FAIL**: CPU-afwijking |
| `game01` | 3,3 Gi / 2,9 Gi | 12G / 9,5G | **1** | 2 | **FAIL**: CPU-afwijking |

**Vaststelling:** RAM en disk kloppen met het budget, maar beide VM's zien maar **1 vCPU** in plaats van 2.

**Oorzaak:** in Proxmox (Hardware → Processors) stond `1 (1 sockets, 1 cores)`. De klonen hebben de ene core van de basis-VM overgenomen, en de aanpassing naar 2 cores is bij het klonen nooit doorgevoerd. Het plan (2 vCPU) en de werkelijke configuratie verschilden dus.

**Oplossing:** per VM Cores = 2 (1 socket), daarna **Shutdown + Start** in Proxmox. Een koude start is nodig, want de CPU-configuratie wordt alleen bij het opstarten van de VM ingelezen.

| VM | `nproc` na de fix | RAM / disk (ongewijzigd) | Status |
|---|---:|---|---|
| `media01` | 2 | 5,3 Gi / 28G | PASS |
| `game01` | 2 | 3,3 Gi / 12G | PASS |
| `edge01` | 1 (gepland: 1) | – | in orde volgens het plan |

**Les:** na het klonen de resources altijd **in de VM zelf** controleren (`nproc`, `free -h`, `lsblk`), niet alleen in het plan. Totaal nu: 5 vCPU, binnen het budget (PVE-01).

## 2026-12-03 – Minecraft, stap 3–4: versies vastgelegd

**Eis:** een vastgelegde en geteste serverversie (§6.11), en geen gedachteloos gebruik van `latest` (§6.2).

| Wat | Keuze | Bron | Waarom |
|---|---|---|---|
| Docker-image | `itzg/minecraft-server:2026.11.1-java25` | Docker Hub-API (tags gefilterd op `2026`) | een vaste release-tag die niet meer verandert. Rollende tags (`latest`, `java25`, ...) wijzigen bij elke nieuwe build. Het standaardimage met Java 25, geen alpine, graalvm of jdk-variant |
| Minecraft-versie | `26.3` (`VERSION=26.3`) | officieel Mojang-versiemanifest (`launchermeta.mojang.com`) | de recentste **stabiele release** (snapshot `26.4-rc-1` bewust niet gekozen). De standaardlauncher kiest die versie ook, dus een client sluit makkelijk aan |

**Probleem tijdens het opzoeken:** `grep -o '"latest":{[^}]*}'` gaf niets terug, omdat de JSON een spatie bevat (`"latest": {`). Opgelost door het begin van het antwoord rechtstreeks te bekijken (`head -c 200`).

## 2026-12-03 – Minecraft, stap 5: Compose-bestand

**Locatie op de VM:** `~/pixelpeak/game01/compose.yml` (volgt de repostructuur `game01/compose.yml` uit §9).

| Eis (§6.11 / §6.2) | Instelling in Compose |
|---|---|
| vanilla, vaste versie | `TYPE: VANILLA`, `VERSION: 26.3`, image `itzg/minecraft-server:2026.11.1-java25` |
| EULA expliciet aanvaard | `EULA: "TRUE"` |
| max. 5 spelers | `MAX_PLAYERS: "5"` |
| Java-heap ≤ 2 GB | `MEMORY: "2G"` |
| container ≤ 2,5 GB RAM | `mem_limit: 2560m` (heap + Java-overhead) |
| CPU-limiet | `cpus: 1.5` (0,5 CPU over voor het OS en de latere kaartservice) |
| beperkte view en simulation distance | `VIEW_DISTANCE: 6`, `SIMULATION_DISTANCE: 4` (standaard 10) |
| online-mode | `ONLINE_MODE: "TRUE"` |
| whitelist | `ENABLE_WHITELIST` + `ENFORCE_WHITELIST`. De lijst is nog leeg, dus niemand kan joinen (veilige standaard) |
| RCON uit | `ENABLE_RCON: "FALSE"`. Het image zet RCON standaard **aan**, dus deze regel is noodzakelijk |
| persistente wereld | het benoemde volume `mc-data:/data` |
| restart, healthcheck | `restart: unless-stopped`, de healthcheck zit in het image (`mc-health`), `stop_grace_period: 60s` om de wereld netjes op te slaan |
| alleen de spelpoort | `ports: "25565:25565"`, geen 25575 |

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `docker compose config --quiet` | geen fouten | `compose OK` | PASS |

## 2026-12-03 – Minecraft, stap 6: eerste start

**Commando's:** `sudo docker compose up -d` → `sudo docker compose ps` → `sudo docker compose logs --tail N minecraft`.

**Docker-poorten en de host-firewall (ontwerpinzicht):** een gepubliceerde poort wordt via DNAT (PREROUTING) naar de container gestuurd en passeert de **forward**-chain, niet de input-chain van `pp_host`. De poort is dus open, ook al staat ze niet in de host-firewall.
- Voor Minecraft is dat gewenst: 25565 moet lokaal open zijn (§6.11).
- Via Tailscale filtert de Tailscale-policy al op de node (alleen `group:minecraft`).
- Online-mode + whitelist vormen de tweede, applicatiespecifieke controle.
- Voor de webbackends op `media01` is dit wél een risico, en daar zijn `DOCKER-USER`-regels nodig.

**Probleem:** `docker compose up -d` gaf `permission denied ... /var/run/docker.sock`. `student` zit niet in de groep `docker`.
- **Beslissing:** zo laten en `sudo docker ...` gebruiken. Lid van de groep `docker` zijn staat gelijk aan root zonder wachtwoord (een container kan de hostschijf mounten).
- Met `sudo` is er een wachtwoordbevestiging en wordt elke actie gelogd: *least privilege* en auditbaarheid.
- `docker compose config` werkte wel zonder sudo, omdat het alleen het bestand leest en niet met de daemon praat.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| image binnengehaald | vaste tag | `itzg/minecraft-server:2026.11.1-java25` (image-info `version=2026.11.1`) | PASS |
| volume | benoemd volume | `game01_mc-data` aangemaakt | PASS |
| proces in de container | niet als root | `Running as uid=1000 gid=1000` | PASS |
| gepubliceerde poorten | alleen 25565, geen 25575 | `0.0.0.0:25565->25565/tcp, [::]:25565->25565/tcp` | PASS |
| status | `healthy` | `Up 3 minutes (healthy)` | PASS |
| server klaar | `Done` | `Done (25.923s)! For help, type "help"` | PASS |

**Logobservaties:**
- `WARNING`-regels over `java.lang.System::load` en `sun.misc.Unsafe` zijn meldingen van Java 25 over verouderde technieken in bibliotheken binnen Minecraft zelf. Ze zijn onschuldig en zijn geen configuratiefout: ruis in de log (Ch1 §6.11).
- `Server empty for 60 seconds, pausing`: een standaardfunctie van vanilla Minecraft. De server pauzeert de wereld als er niemand online is, wat CPU bespaart. Hij hervat automatisch wanneer een speler joint.

## 2026-12-03 – Minecraft, stap 7: beveiligingsinstellingen geverifieerd

**Waarom:** bewijzen dat de eisen uit §6.11 echt actief zijn in de server, en niet alleen in het Compose-bestand staan.

**1. Effectieve serverconfiguratie** (`docker exec minecraft grep ... /data/server.properties`):

| Instelling | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `enable-rcon` | false | false | PASS |
| `online-mode` | true | true | PASS |
| `white-list` | true | true | PASS |
| `enforce-whitelist` | true | true | PASS |
| `max-players` | ≤ 5 | 5 | PASS |
| `view-distance` | beperkt | 6 | PASS |
| `simulation-distance` | beperkt | 4 | PASS |
| `server-port` | 25565 | 25565 | PASS |

**2. Listeners op de host** (`ss -tlnp | grep -E ':(25565|25575)\b'`):

| Poort | Verwacht | Werkelijk | Status |
|---|---|---|---|
| 25565/tcp | luistert | `0.0.0.0:25565` en `[::]:25565` (via `docker-proxy`) | PASS |
| 25575/tcp (RCON) | luistert **niet** | geen resultaat | PASS |

**3. Resourceverbruik** (`docker stats --no-stream`, server inactief, zonder spelers):

| CPU | RAM / limiet | RAM % | PIDs |
|---|---|---|---|
| 0,84 % | 1012 MiB / 2,5 GiB | 39,5 % | 35 |

De containerlimiet van 2,5 GiB is actief en het verbruik ligt ruim eronder. Te herhalen met een speler online voor de vergelijking.

## 2026-12-03 – Minecraft, stap 8: bereikbaarheid lokaal vs. Tailscale

**Testtoestel:** de laptop van de beheerder.
- Labpad: via de school-VPN (NetBird `wt0`, 100.78.97.64).
- Tailscale-pad: 100.94.52.111.
- Identiteit: lid van `group:it-admins`, **niet** van `group:minecraft`.

| Test | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| lokaal labadres | `Test-NetConnection 10.20.27.193 -Port 25565` | TCP lukt | `TcpTestSucceeded : True` (interface `wt0`) | PASS |
| via Tailscale, niet-lid van `group:minecraft` | `Test-NetConnection 100.84.147.116 -Port 25565` | TCP geweigerd | `TcpTestSucceeded : False` (interface `Tailscale`), `PingSucceeded : True` | PASS (negatief) |

**Interpretatie:**
- De server luistert echt (lokaal lukt het) en de node is bereikbaar via Tailscale (ping lukt).
- Toch faalt TCP 25565 via Tailscale. De enige laag die dat verklaart, is de **Tailscale-policy**: `group:it-admins` krijgt op `tag:game` alleen tcp:22, en tcp:25565 is alleen voor `group:minecraft`.
- Zo wordt aangetoond dat *tailnetlidmaatschap ≠ toegang tot alle poorten* (§6.3) en dat *deny by omission* werkt.
- Dit is een deel van MC-02 (een niet-toegelaten externe gebruiker bereikt Minecraft niet via Tailscale). Het volledige MC-02 volgt met een aparte testidentiteit.

**Opmerking over de ping:** Tailscale laat ICMP-echo toe naar een node waarvoor de bron al een grant heeft (hier tcp:22), en de host-firewall laat ICMP toe. Een geslaagde ping bewijst dus bereikbaarheid van de node, geen toegang tot een poort.

## 2026-12-03 – Minecraft, stap 9: testidentiteit playtester

**Wat:** een tweede account uitgenodigd in het tailnet via **Users → Invite users**, en de uitnodiging aanvaard met dat account. De uitnodigingslink is niet bewaard (§10).

**Waarom:** VPN-02 en MC-01 vragen een playtester met een **eigen identiteit**, gescheiden van de beheerder (§6.4: *"documenteer afzonderlijke testidentiteiten"*). Via een uitnodiging komt het account in het bestaande tailnet als gewoon lid. Zelf inloggen zonder uitnodiging zou een nieuw, apart tailnet maken.

| Gebruiker | Login | Rol | Doel |
|---|---|---|---|
| beheerder | `<beheerder>@github` | Owner | IT-beheer (`group:it-admins`) |
| playtester (test) | `<playtester>@gmail.com` | Member | Minecraft-playtester (`group:minecraft`) |

**Twee identiteiten voor Minecraft (netwerk vs. applicatie):**
- het **Tailscale-account** van de playtester bepaalt de **netwerk**toegang tot `game01:25565` (de Tailscale-policy);
- het **Minecraft-account** (een gekochte Java-licentie) bepaalt de **speltoegang** (online-mode + whitelist).

## 2026-12-03 – Minecraft, stap 10: playtester in de Tailscale-policy

**Wijziging:** `"group:minecraft": ["<playtester>@gmail.com"]` en een tweede policytest:

```json
{
  "src":    "<playtester>@gmail.com",
  "accept": ["tag:game:25565", "tag:edge:80", "tag:edge:53"],
  "deny":   ["tag:game:22", "tag:edge:22", "tag:media:22", "tag:media:8096", "tag:game:25575"]
}
```

| De playtester mag | Waarom | De playtester mag niet | Waarom |
|---|---|---|---|
| `tag:game:25565` | lid van `group:minecraft` (VPN-02) | `tag:*:22` | SSH alleen voor IT (§6.1) |
| `tag:edge:80/53` | elke tailnetgebruiker mag Traefik en DNS bereiken (§6.4) | `tag:media:8096` | Jellyfin nooit rechtstreeks (PRX-02) |
| | | `tag:game:25575` | RCON nooit (MC-02) |

**Problemen bij het bewerken:**
1. De voorbeeldtekst (placeholder) voor het e-mailadres was letterlijk overgenomen en de groep was nog leeg. De test faalde en Tailscale weigerde op te slaan. Dat is gewenst gedrag: een foutieve policy gaat niet live (Ch6 §10).
2. De sluitende `}` van het policybestand ontbrak, wat een syntaxfout gaf.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| policy opslaan (beide tests worden automatisch uitgevoerd) | opgeslagen | opgeslagen ("ok") | PASS |

**Privacy:** in de repoversie (`docs/access/tailscale-policy.md`) wordt het e-mailadres vervangen door `<playtester>@gmail.com`.

## 2026-12-03 – Minecraft, stap 11: laptop als playtester (tweede Tailscale-profiel)

**Wat:** op de laptop een tweede Tailscale-profiel toegevoegd voor de playtester. Met `tailscale switch` wordt er gewisseld tussen het beheerder- en het playtesterprofiel. Elk profiel is in het tailnet een apart toestel met een eigen eigenaar.

**Problemen en bijsturing:**
1. Via de knop "Add another account" opende de browser telkens automatisch de bestaande sessie van de beheerder.
   - Oplossing: `tailscale login` in PowerShell en de loginlink geopend in een **privévenster**, zonder actieve sessies. De link is niet bewaard (§10).
2. De eerste login kwam terecht in een **apart, persoonlijk tailnet** van het playtesteraccount (`<playtester>@gmail.com`), en niet in het project-tailnet.
   - Hetzelfde account kan lid zijn van meerdere tailnets. Herkenbaar aan de kolom *Tailnet* in `tailscale switch --list`.
   - Opgelost door opnieuw in te loggen en in het keuzescherm `<tailnet>` te kiezen.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale switch --list` | een actief profiel in `<tailnet>` met het playtesteraccount | `4dcc  <tailnet>  <playtester>@gmail.com*` | PASS |
| `tailscale status` | het playtestertoestel + alleen `edge01` en `game01` | `laptop-van-tibo-1` (100.123.214.111, eigenaar playtester), `edge01`, `game01`. **`media01` is onzichtbaar** | PASS |

**Interpretatie:** de playtester heeft grants naar `tag:edge` (80/53, als `autogroup:member`) en `tag:game` (25565, als `group:minecraft`), maar **geen enkele** naar `tag:media`. Daarom krijgt dit toestel `media01` niet eens te zien: least privilege op het niveau van de netwerkkaart.

**Op te ruimen na de opdracht:**
- het per ongeluk gebruikte persoonlijke tailnet van het playtesteraccount (profiel `797d`);
- het playtesterprofiel (`4dcc`) en het playtestertoestel `laptop-van-tibo-1` uit het project-tailnet.

## 2026-12-03 – Minecraft, stap 12: runtime-tests als playtester

**Testtoestel:** de laptop met het playtesterprofiel (`laptop-van-tibo-1`, 100.123.214.111, eigenaar `<playtester>@gmail.com`, lid van `group:minecraft`).

| Test-ID | Test | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|---|
| **VPN-02** | de playtester bereikt `game01` op TCP/25565 via Tailscale | `Test-NetConnection 100.84.147.116 -Port 25565` | True | `TcpTestSucceeded : True` (interface Tailscale) | PASS |
| SEC-02 / VPN-04 (deel) | de playtester heeft geen SSH op `game01` | `Test-NetConnection 100.84.147.116 -Port 22` | False | `False` (ping True) | PASS |
| SEC-02 | de playtester heeft geen SSH op `edge01` | `Test-NetConnection 100.79.247.2 -Port 22` | False | `False` (ping True) | PASS |

**Vergelijking met de beheerder** (zelfde laptop, zelfde servers, ander Tailscale-profiel; zie stap 8 en Tailscale stap 11):

| Identiteit | `game01:25565` | `game01:22` | `edge01:22` | `media01` zichtbaar |
|---|---|---|---|---|
| beheerder (`group:it-admins`) | ❌ geweigerd | ✅ | ✅ | ja |
| playtester (`group:minecraft`) | ✅ | ❌ geweigerd | ❌ geweigerd | nee |

**Conclusie:** het resultaat hangt alleen af van de **identiteit** en niet van het toestel of het netwerk. Toegang via Tailscale is identity-based. *Deny by omission* werkt in beide richtingen (§6.3, §6.4). De ping lukt telkens, maar de TCP-poort niet: de node is bereikbaar en de policy weigert de poort.

**Nog open voor Minecraft:** MC-01 (echt joinen met een gekochte client + whitelist), MC-02 volledig (RCON niet bereikbaar, het niet-lid is al getest in stap 8), het behoud van de wereld na een herstart, en Split DNS (`DNS-01`).

## 2026-12-03 – Minecraft, stap 13: whitelist (declaratief, buiten Git)

**Wat:**
- In `~/pixelpeak/game01/.env` (rechten `600`, **niet in Git**) staat `MC_WHITELIST=<speler>`.
- In `compose.yml` zijn twee regels toegevoegd onder `ENFORCE_WHITELIST`:
  ```yaml
  WHITELIST: "${MC_WHITELIST}"           # spelers uit .env (niet in Git)
  EXISTING_WHITELIST_FILE: "SYNCHRONIZE" # .env is de waarheid (ook bij verwijderen)
  ```
- Daarna `docker compose config --quiet` → `sudo docker compose up -d`. De container is opnieuw aangemaakt, de wereld blijft in het volume.

**Waarom zo:**
- RCON is uit, dus er is geen beheerkanaal naar de serverconsole. De whitelist wordt **declaratief** beheerd.
- `.env` buiten Git, omdat §10 geen onnodige whitelistgegevens in de repo toelaat.
- Met `SYNCHRONIZE` is de lijst in `.env` de enige bron. Wie uit `.env` verwijderd wordt, verdwijnt bij de volgende `up -d` ook uit `whitelist.json`, en `ENFORCE_WHITELIST` zet een online speler dan meteen buiten. Zo wordt offboarding (§6.6, stap 7) een reproduceerbare handeling.

**Fout onderweg:** de voorbeeldtekst `JOUW_MC_NAAM` was letterlijk overgenomen. Dat is gezien met `cat .env` en verbeterd vóór het toepassen.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `grep -A2 ENFORCE_WHITELIST compose.yml` | twee nieuwe regels, juist ingesprongen | zoals verwacht | PASS |
| `docker exec minecraft cat /data/whitelist.json` | de speler met een UUID | `[{"name":"<speler>","uuid":"77cc…"}]` | PASS |

De UUID is automatisch opgezocht bij Mojang. Dat bevestigt dat het een bestaand, gekocht Java-account is (dit hoort bij `online-mode`).

## 2026-12-03 – Minecraft, stap 14: MC-01, echt joinen via Tailscale

**Testopstelling:**
- Laptop met het playtesterprofiel actief (`4dcc`, tailnet `<tailnet>`, `<playtester>@gmail.com`, 100.123.214.111).
- Minecraft Java Edition **26.3** met een gekochte licentie.
- Serveradres `100.84.147.116` (het Tailscale-IP van `game01`).

**Keten:** client → Tailscale (policy: `group:minecraft` → `tag:game:25565`) → `game01:25565` → Docker → container → online-mode (Mojang-authenticatie) → whitelist → in de wereld.

| Bewijs | Bron | Inhoud | Status |
|---|---|---|---|
| client in de wereld | screenshot met F3 | `Minecraft 26.3 (26.3/vanilla)`, `"vanilla" server`, speler in de overworld | PASS |
| online-mode-authenticatie | serverlog | `UUID of player <speler> is 77cc…` (de UUID komt overeen met `whitelist.json`) | PASS |
| verbinding via Tailscale | serverlog | `<speler>[/100.123.214.111:12388] logged in` (de bron is het Tailscale-IP van het playtestertoestel) | PASS |
| join | serverlog | `<speler> joined the game` | PASS |

**MC-01: PASS.** Een toegelaten (`group:minecraft`) en gewhiteliste playtester joint de server via Tailscale.

**Incident onderweg: dubbele sleutel in `compose.yml`.**
- **Symptoom:** `docker compose logs` gaf `mapping key "WHITELIST" already defined at line 21`.
- **Oorzaak:** het `sed`-commando dat twee regels **toevoegt** (stap 13), was twee keer uitgevoerd. Zo'n commando is niet idempotent. De draaiende container was nog aangemaakt met de correcte versie, maar elk `compose`-commando las het foute bestand.
- **Oplossing:**
  1. `grep -n WHITELIST compose.yml` toonde de duplicaten op de regels 23–24;
  2. back-up met `cp compose.yml compose.yml.bak`;
  3. `sed -i '23,24d' compose.yml`;
  4. `docker compose config --quiet` gaf OK;
  5. `up -d` gaf "Running" (niet opnieuw aangemaakt, want de inhoud was identiek).
- **Les:** commando's die iets toevoegen eerst controleren (bestaat het al?), en na elke wijziging valideren met `docker compose config`.

**Waarneming: `Can't keep up! Is the server overloaded? Running 2000–4000ms behind`** tijdens de eerste minuten van de join.
- Waarschijnlijke oorzaak: bij de eerste join genereert de server nieuwe chunks rond de speler, op maximaal 1,5 vCPU (`cpus: 1.5`) in een **geneste** VM.
- Te volgen met `docker stats` terwijl een speler online is. Als het blijft: `VIEW_DISTANCE` verlagen of de wereld vooraf laten genereren. Hoort bij de resourcemonitoring (§4.1).

**Resourcemeting met een speler online** (`sudo docker stats --no-stream minecraft`):

| Toestand | CPU % | RAM / limiet | PIDs |
|---|---|---|---|
| inactief (stap 7) | 0,84 % | 1012 MiB / 2,5 GiB | 35 |
| 1 speler online, rondlopen | 49,71 % | 1,343 GiB / 2,5 GiB (53,7 %) | 39 |

- `docker stats` drukt CPU uit ten opzichte van **één** core: 49,71 % ≈ 0,5 core van de limiet van 1,5. Het RAM blijft ruim onder de containerlimiet.
- De momentopname toont dus **geen** constante overbelasting. De lag past bij korte pieken tijdens het genereren van chunks bij de eerste join, in een geneste VM.
- Bijsturen is niet nodig voor 1–5 testspelers. Te herhalen bij de demo.

## 2026-12-03 – Minecraft, stap 15: wereld blijft bewaard na herstart

**Werkwijze:**
1. In het spel een herkenbaar spoor nagelaten (blokken weggehaald) en de coördinaten genoteerd met F3. Screenshot vóór.
2. De server verlaten.
3. `sudo docker compose down` stopt **en verwijdert** de container. Het benoemde volume blijft, want er is geen `-v` gebruikt.
4. `sudo docker compose up -d` maakt een **nieuwe** container aan op hetzelfde volume.
5. Opnieuw gejoind en naar dezelfde coördinaten gegaan. Screenshot na.

**Waarom `down` in plaats van `restart`:** het is strenger. De container wordt echt weggegooid, wat bewijst dat de wereld in het **volume** zit en niet in de wegwerpcontainer.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `down` | container verwijderd, netjes gestopt | `Container minecraft Removed 29.5s`: de server kreeg tijd om de wereld op te slaan (`stop_grace_period: 60s`) | PASS |
| `up -d` + `ps` | nieuwe container | `CREATED 26 seconds ago`, `health: starting` | PASS |
| volume | bestaat nog | `local  game01_mc-data` | PASS |
| spoor in de wereld | nog aanwezig op dezelfde coördinaten | nog aanwezig | PASS |

## 2026-12-03 – Minecraft, stap 16: MC-02, RCON niet bereikbaar

**Testtoestel:** de laptop met het playtesterprofiel (`4dcc`).

| Test | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| RCON via het labpad | `Test-NetConnection 10.20.27.193 -Port 25575` | False | `TcpTestSucceeded : False` (wt0, ping True) | PASS |
| RCON via Tailscale | `Test-NetConnection 100.84.147.116 -Port 25575` | False | `TCP connect ... failed` | PASS |

**Drie lagen van bewijs voor "RCON is uit":**
1. de configuratie: `enable-rcon=false` in `server.properties` (stap 7);
2. de host: er luistert niets op 25575 volgens `ss -tlnp` (stap 7), en er is geen gepubliceerde Docker-poort;
3. het netwerk: geen verbinding via het lab of via Tailscale (deze stap). Via Tailscale weigert de policy bovendien alles behalve 25565 voor `group:minecraft`.

**MC-02: PASS.**
- Niet-toegelaten externe gebruiker: de beheerder (niet in `group:minecraft`) kreeg via Tailscale geen 25565 (stap 8).
- RCON is op geen enkel pad bereikbaar (deze stap).

**Stand Minecraft (§6.11):** alle eisen ingevuld. VPN-02, MC-01 en MC-02 PASS, en de wereld blijft bewaard na een herstart. Nog open: **VPN-03** (een media-only testidentiteit, met de teammate) en **DNS-01** (Split DNS, na de DNS-server op `edge01`).

## 2026-12-03 – Minecraft, stap 17: zelfde speler, twee paden (beheerderprofiel)

**Wat:** de laptop teruggezet naar het beheerderprofiel (`tailscale switch aa03`, `<beheerder>@github`, **niet** in `group:minecraft`). Daarna in de Minecraft-client beide adressen geprobeerd met hetzelfde gewhiteliste Minecraft-account.

| Pad | Adres | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| Tailscale | `100.84.147.116:25565` | geen verbinding (policy) | geen verbinding | PASS |
| lab (via de school-VPN) | `10.20.27.193:25565` | join lukt (whitelist) | join lukt | PASS |

**Inzicht (netwerktoegang vs. applicatietoegang):**
- De Tailscale-policy beslist **alleen** over verkeer dat via Tailscale loopt.
- Op het lokale labpad (dat volgens §6.11 rechtstreeks bereikbaar moet zijn) is de **whitelist** de enige controle.
- Via Tailscale zijn er twee lagen: de policy + de whitelist.
- Dezelfde Minecraft-identiteit wordt dus verschillend behandeld, afhankelijk van de **netwerkidentiteit** en het pad.
- Een open sessie valt weg bij het wisselen van profiel, omdat het toestel dan een ander Tailscale-IP krijgt.

## 2026-12-03 – DNS, stap 1–5: interne DNS op `edge01` (CoreDNS, split-horizon)

**Doel (§6.4, §6.5):** de namen `*.pixelpeak.test` oplossen voor lab- en tailnetgebruikers, met een **verschillend antwoord per herkomst**:
- tailnetgebruikers kunnen `10.20.27.x` niet bereiken (geen subnetrouter), dus zij krijgen Tailscale-adressen;
- labgebruikers krijgen labadressen.

**Ontwerp:** CoreDNS met twee server-blokken (views) voor dezelfde zone, elk gebonden (`bind`) aan één adres van `edge01`. Het adres waarop de vraag binnenkomt, bepaalt de view.

| Naam | Lab-view (`bind 10.20.27.191`) | Tailnet-view (`bind 100.79.247.2`) |
|---|---|---|
| `jellyfin`, `auth`, `admin`, `join`, `map` | 10.20.27.191 (Traefik) | 100.79.247.2 (Traefik) |
| `minecraft` | 10.20.27.193 (`game01`, rechtstreeks) | 100.84.147.116 (`game01`, rechtstreeks) |

**Keuzes:**

| Keuze | Waarom |
|---|---|
| CoreDNS `coredns/coredns:1.15.0` | klein (`edge01` heeft 1,5 GB), één leesbaar configbestand, container (§6.2), vaste versie (multi-arch-tag zonder architectuurvoorvoegsel) |
| alleen de zone `pixelpeak.test` | **geen open resolver**: andere domeinen krijgen REFUSED (geen misbruik voor amplificatie, geen recursie voor derden) |
| `network_mode: host` | `bind` op de echte adressen van `edge01` is nodig voor split-horizon |
| hardening | `read_only`, `cap_drop: ALL` + `cap_add: NET_BIND_SERVICE` (poort 53), `mem_limit: 64m`, `cpus: 0.25` |
| zonebestanden + `file`-plugin | een echte SOA en NS, correcte NXDOMAIN en NODATA (zie het probleem hieronder) |

**Bestanden op de VM (`~/pixelpeak/edge01/`):**
- `compose.yml` (service `dns`, mount `./dns:/etc/coredns:ro`);
- `dns/Corefile`;
- `dns/db.pixelpeak.test.lab`;
- `dns/db.pixelpeak.test.tailnet` (serienummer `2026120301`, TTL 300, negative TTL 60).

**Firewall:** door `network_mode: host` is er **geen** Docker-DNAT, en het verkeer passeert de input-chain van `pp_host`. Dat is anders dan bij Minecraft. Twee regels toegevoegd:

```
meta l4proto { tcp, udp } th dport 53 ip saddr { 10.20.0.0/16, 10.21.0.0/16 } accept
iifname "tailscale0" meta l4proto { tcp, udp } th dport 53 accept
```

DNS gebruikt UDP en TCP (TCP voor grote antwoorden). Via Tailscale beperkt de policy het al tot `autogroup:member` → tcp/udp 53.

**Voorcontroles:**
- `ss -tulpn | grep ':53\b'` gaf niets: de poort was vrij;
- `tailscale ip -4` = 100.79.247.2.

**Problemen en bijsturing:**
1. **Eerste versie (`hosts`-plugin): een onbekende naam gaf SERVFAIL in plaats van NXDOMAIN.**
   - De `hosts`-plugin heeft geen SOA en geeft daarom bewust SERVFAIL ("serverprobleem") voor onbekende namen.
   - Dat is semantisch fout, want clients gaan dan opnieuw proberen.
2. **Tweede versie (`hosts` + `fallthrough` + `template ... NXDOMAIN`): plots gaf álles NXDOMAIN, ook `jellyfin`.**
   - **Oorzaak:** CoreDNS voert plugins uit in een **vaste, ingebouwde volgorde** (`plugin.cfg`), niet in de volgorde van de Corefile. `template` komt vóór `hosts` en beantwoordde dus elke vraag.
   - Ontdekt dankzij de regressietest (ook de bekende naam opnieuw testen).
   - **Les:** een aanname over de uitvoeringsvolgorde altijd controleren, en na elke wijziging ook testen wat al werkte.
3. **Definitieve versie:** klassieke zonebestanden met de `file`-plugin, één per view. Dat is het standaardmechanisme van DNS en geeft correcte SOA, NXDOMAIN en NODATA.
   - De Windows-DNS-cache is vóór de hertest gewist (`Clear-DnsClientCache`): het foute negatieve antwoord kon nog 60 seconden in de cache staan.

**Tests (vanaf de laptop, beheerderprofiel; `Resolve-DnsName <naam> -Server <server> -DnsOnly`):**

| Vraag | Server (view) | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| `jellyfin.pixelpeak.test` A | 10.20.27.191 (lab) | 10.20.27.191 | 10.20.27.191 (TTL 300, NS in Authority) | PASS |
| `minecraft.pixelpeak.test` A | 10.20.27.191 (lab) | 10.20.27.193 | 10.20.27.193 (eerste versie) | PASS |
| `jellyfin.pixelpeak.test` A | 100.79.247.2 (tailnet) | 100.79.247.2 | 100.79.247.2 (eerste versie) | PASS |
| `minecraft.pixelpeak.test` A | 100.79.247.2 (tailnet) | 100.84.147.116 | 100.84.147.116 | PASS |
| `bestaatniet.pixelpeak.test` | 10.20.27.191 | NXDOMAIN | `DNS_ERROR_RCODE_NAME_ERROR` (NXDOMAIN) | PASS |
| `jellyfin.pixelpeak.test` AAAA | 10.20.27.191 | NODATA (geen fout, SOA in Authority) | alleen SOA `ns.pixelpeak.test` / `it.pixelpeak.test` / 2026120301 | PASS |
| `google.com` | 10.20.27.191 | REFUSED (geen open resolver) | `RCODE_REFUSED` | PASS |

**Nog te doen:** Split DNS in Tailscale (tailnetclients sturen `pixelpeak.test` automatisch naar 100.79.247.2), daarna DNS-01.

## 2026-12-03 – DNS, stap 6: Split DNS in Tailscale

**Wat:** in de Tailscale-console → DNS → Nameservers → Custom: `100.79.247.2`, met **Restrict to domain** (Split DNS) = `pixelpeak.test`.

**Waarom (§6.4, Ch6 §15):**
- Tailnetclients sturen vragen voor `pixelpeak.test` automatisch naar de tailnet-view van CoreDNS op `edge01`. Al het andere DNS-verkeer blijft via de gewone resolver van het toestel lopen.
- Gebruikers hoeven niets in te stellen.
- De servers hebben `--accept-dns=false`, zodat `edge01` niet via zichzelf gaat resolven.

**Tests (laptop, beheerderprofiel, zonder `-Server`, na `Clear-DnsClientCache`; met `Resolve-DnsName`, omdat `nslookup` de Split DNS-regels van Windows negeert):**

| Vraag | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `jellyfin.pixelpeak.test` | 100.79.247.2 (tailnet-view) | 100.79.247.2, NS `ns.pixelpeak.test` | PASS |
| `minecraft.pixelpeak.test` | 100.84.147.116 | 100.84.147.116 | PASS |
| `google.com` | gewoon extern antwoord (niet via CoreDNS) | externe A- en AAAA-records | PASS |

## 2026-12-03 – DNS, stap 7: DNS-01 en Minecraft op naam

| Test | Identiteit | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| `Resolve-DnsName map.pixelpeak.test` | beheerder | 100.79.247.2 | 100.79.247.2 | PASS |
| `Resolve-DnsName minecraft.pixelpeak.test` | playtester (`4dcc`) | 100.84.147.116 | 100.84.147.116 | PASS |
| Minecraft-join op `minecraft.pixelpeak.test` | playtester | join lukt | join lukt | PASS |

**DNS-01: PASS.** Jellyfin (stap 6), de wereldkaart en Minecraft worden via Split DNS correct opgelost.

**§6.11 "een playtester bereikt de server via Tailscale en Split DNS": aangetoond.**

## 2026-12-03 – Traefik, stap 1: backendcontrole Jellyfin (gebouwd door de teammate)

| Test | Vanaf | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| `curl -sI http://10.20.27.192:8096/health` | `edge01` | 200 | `HTTP/1.1 200 OK`, `Server: Kestrel` | PASS |
| `curl -s .../health` | `edge01` | `Healthy` | `Healthy` | PASS |
| `Test-NetConnection 10.20.27.192 -Port 8096` | laptop (lab via wt0) | **False** (PRX-02) | **True** | **OPEN** |

**Vaststelling:** Jellyfin is nog **rechtstreeks** bereikbaar voor eindgebruikers op 8096, wat PRX-02 schendt.
- Oorzaak: een gepubliceerde Docker-poort passeert de forward-chain, niet `pp_host`, en er zijn nog geen `DOCKER-USER`-regels.
- Open punt voor de teammate (M5: backendpoorten alleen vanaf 10.20.27.191). Na de fix wordt deze test herhaald.

## 2026-12-03 – Troubleshooting uitnodigingspagina op `media01` (samen met de teammate)

**Symptoom:** `10.20.27.192:8081` gaf geen antwoord, terwijl M5 (`DOCKER-USER`) nog niet actief was. 8081 hoorde dus nog bereikbaar te zijn, net zoals Jellyfin op 8096.

**Methodische analyse:**

| Stap | Commando | Resultaat | Conclusie |
|---|---|---|---|
| 1 | `ss -tlnp \| grep 8081` | `10.20.27.192:8081 ... docker-proxy` | de poort is correct gepubliceerd op de host |
| 2 | `curl -v http://10.20.27.192:8081/` | `Connection refused` | Docker stuurt het verkeer door, maar in de container luistert niets |
| 3 | `docker ps --format '... {{.Ports}} ...'` | `80/tcp, 10.20.27.192:8081->8080/tcp` | **oorzaak:** het nginx-image luistert op **80**, de mapping wijst naar **8080** |

**Oorzaak:** de mapping `8081:8080` kwam uit het ontwerp, waar een eigen `nginx.conf` met `listen 8080;` bij hoorde. Die was niet gemount. De healthcheck testte ook `127.0.0.1:8080`.

**Oplossing** (in `/srv/pixelpeak/join-page/compose.yml`):
- de mapping `10.20.27.192:8081:8080` → `10.20.27.192:8081:80`;
- de healthcheck `127.0.0.1:8080/` → `127.0.0.1:80/`.

De hostpoort 8081 blijft gelijk, dus het poortcontract met Traefik is ongewijzigd.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `docker compose ps` | healthy | `join-page ... Up 31 seconds (healthy)  10.20.27.192:8081->80/tcp` | PASS |
| `curl -sI http://10.20.27.192:8081/` | 200 | `HTTP/1.1 200 OK`, `Server: nginx/1.29.8` | PASS |

**Les:** een gepubliceerde poort bewijst alleen dat **Docker** luistert, niet dat de **applicatie** erachter op die poort luistert. Altijd ook functioneel testen (`curl`).

**Opmerkingen voor de teammate (nog op te volgen):**
1. **`Found orphan containers (jellyfin)`**: de compose-bestanden in `/srv/pixelpeak/jellyfin` en `/srv/pixelpeak/join-page` delen dezelfde **projectnaam**.
   - **Nooit `--remove-orphans` gebruiken**: dat zou Jellyfin verwijderen.
   - Oplossen met een unieke `name:` per bestand, of beter: één `media01/compose.yml` (de repostructuur van §9, en nodig voor de Docker-netwerken van §5.3).
2. Image-tag `nginx:1.29-alpine` is **rollend** (de patch kan veranderen). Vastzetten op `nginx:1.29.8-alpine` (§6.2).
3. De header `Server: nginx/1.29.8` lekt de versie. Optioneel `server_tokens off;`.
4. Jellyfin `jellyfin/jellyfin:10.11.3` is wel een vaste versie. ✅

## 2026-12-03 – Traefik, stap 2–4: basis op `edge01`

**Versie:** `traefik:v3.8.0` (volledig vast). Niet gekozen:
- de rollende tags `v3.8`, `v3`, `latest`;
- de codenaamtags (`salers`, ...);
- de oude major `v2.11`.

**Ontwerp:**

| Begrip | Invulling |
|---|---|
| entrypoint `web-lab` | `10.20.27.191:80` (lokale labgebruikers) |
| entrypoint `web-ts` | `100.79.247.2:80` (tailnetgebruikers) |
| entrypoint `traefik` | `127.0.0.1:8090`: dashboard + ping, **alleen lokaal** (voor IT via een SSH-tunnel) |
| statische config | `traefik/traefik.yml` (entrypoints, providers, logging, global). Een wijziging vraagt een herstart |
| dynamische config | `traefik/dynamic/*.yml` (routers, services, middlewares). Wordt live ingelezen (`watch: true`) |
| provider | **file**, geen Docker-provider. Er is **geen `docker.sock`** gemount, want toegang tot de socket is gelijk aan root, en de backends staan toch op andere VM's |
| container | `network_mode: host`, `read_only`, `cap_drop: ALL` + `NET_BIND_SERVICE`, `no-new-privileges`, healthcheck `traefik healthcheck --ping`, `mem_limit: 256m`, `cpus: 0.5` |
| access log | headers worden niet gelogd (`defaultMode: drop`): geen cookies, Authorization of tokens in de logs |

**Firewall (`pp_host`):** door het host-netwerk loopt het verkeer door de input-chain. Toegevoegd:

```
tcp dport 80 ip saddr { 10.20.0.0/16, 10.21.0.0/16 } accept
iifname "tailscale0" tcp dport 80 accept
```

**Problemen onderweg:** bij het plakken van een lang blok bleef de shell hangen in een heredoc (`>`), en de gebruiker brak af met Ctrl+C.
- Eerst gecontroleerd dat er niets dubbel toegevoegd was (`grep -c '^  traefik:' compose.yml` = 0).
- Daarna alleen het ontbrekende blok opnieuw uitgevoerd.
- Toevoegingen gebeuren voortaan idempotent (`grep -q ... || tee -a ...`).

**Globale instellingen (na het lezen van de logwaarschuwingen):**
- De exacte optienamen zijn opgezocht met `traefik --help | grep`, in plaats van ze te gokken. Het gaat om een recente optie.

```yaml
global:
  checkNewVersion: false         # geen update-check naar buiten vanuit de DMZ
  sendAnonymousUsage: false      # geen gebruiksstatistieken
  aliasHeadersStrategy: delete   # anti header-spoofing
```

- `aliasHeadersStrategy: delete`: headers die een andere header nabootsen (bv. `X_authentik_username` voor `X-authentik-username`) worden verwijderd.
  - Veel backends (CGI, WSGI, PHP, nginx) lezen `_` en `-` als hetzelfde, waardoor een client anders de identity-headers van forward auth zou kunnen vervalsen.
  - Dit is relevant voor IAM-02 en MAP-03.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `docker compose config` | geldig, 2 services | `compose OK`, `dns:` + `traefik:` | PASS |
| listeners (`ss -tlnp \| grep traefik`) | alleen de 3 bedoelde adressen, geen `0.0.0.0:80` | `10.20.27.191:80`, `100.79.247.2:80`, `127.0.0.1:8090` | PASS |
| firewall | 2 regels tcp 80 | aanwezig | PASS |
| healthcheck | healthy | `Up (healthy)` | PASS |
| logs na het toevoegen van `global` | geen aliasHeaders-WRN, geen versiecheck | `Version check is disabled`, `Stats collection is disabled`, geen aliasHeaders-WRN | PASS |

**Overige logmeldingen:**
- `Starting provider *acme.ChallengeTLSALPN` start standaard mee, maar wordt niet gebruikt.
- `WRN Traefik can reject some encoded characters in the request path` is informatief: Traefik weigert standaard verdachte gecodeerde tekens in paden. Dat is de veilige standaard en blijft zo.

## 2026-12-03 – Traefik, stap 5: eerste route `join.pixelpeak.test`

**Wat:** `traefik/dynamic/join.yml` met:
- de router `join`: entrypoints `web-lab` + `web-ts`, regel ``Host(`join.pixelpeak.test`)``;
- de service `join`: `http://10.20.27.192:8081` (poortcontract).

Een apart dynamisch bestand per dienst houdt het overzichtelijk. Er was geen herstart nodig, want de file-provider leest live in. Geen fouten in de log.

**Tests (laptop, beheerderprofiel, `curl.exe -sI`; in PowerShell 5.1 is `curl` een alias van `Invoke-WebRequest`):**

| Test | Pad | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| `http://join.pixelpeak.test/` | Split DNS → 100.79.247.2 → `web-ts` | 200 | `HTTP/1.1 200 OK`, `Server: nginx/1.29.8` | PASS |
| `-H "Host: join.pixelpeak.test" http://10.20.27.191/` | labadres → `web-lab` | 200 | `HTTP/1.1 200 OK` | PASS |
| `-H "Host: bestaatniet.pixelpeak.test" http://10.20.27.191/` | een onbekende host | 404 (geen router = niets doorsturen) | `HTTP/1.1 404 Not Found` (van Traefik zelf) | PASS |

**Interpretatie:**
- Host-based routing werkt.
- Het lokale en het Tailscale-entrypoint bieden dezelfde route (§6.5).
- Een onbekende host wordt niet doorgestuurd (*deny by omission*).
- De pagina vereist geen login (§6.7). Dit is een deel van WEB-01.
- WEB-02 (alleen `edge01` bereikt de backendpoort) volgt na M5 (`DOCKER-USER`, teammate).

## 2026-12-03 – Traefik, stap 6: centrale security headers

**Wat:**
- `traefik/dynamic/middlewares.yml` bevat de middleware `security-headers`.
- Die hangt aan de router `join` (`middlewares: [security-headers]`, idempotent toegevoegd met `grep -q ... || sed`).

| Header | Waarom |
|---|---|
| `X-Frame-Options: DENY` (`frameDeny`) | geen clickjacking via iframes |
| `X-Content-Type-Options: nosniff` | de browser raadt geen inhoudstype (geen "afbeelding" als script) |
| `Referrer-Policy: strict-origin-when-cross-origin` | geen volledige URL's lekken naar andere sites |
| `Permissions-Policy: camera=(), microphone=(), geolocation=()` | geen toegang tot gevoelige browser-API's |
| `Server: ""`, `X-Powered-By: ""` | de versie van de backend niet lekken (*information disclosure*) |

**Bewust niet:**
- **HSTS:** dit lab gebruikt HTTP, en HSTS hoort bij HTTPS.
- **Een strenge CSP:** die breekt vaak Jellyfin en Authentik.

§6.5 vraagt headers "waar ze de applicatie niet breken". Dat wordt per dienst beoordeeld.

| Controle (`curl.exe -sI http://join.pixelpeak.test/`) | Verwacht | Werkelijk | Status |
|---|---|---|---|
| de 4 security headers | aanwezig | `Permissions-Policy`, `Referrer-Policy`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY` | PASS |
| `Server`-header | verdwenen | niet meer aanwezig (was `nginx/1.29.8`) | PASS |
| pagina | 200 | `HTTP/1.1 200 OK` | PASS |

## 2026-12-03 – Traefik, stap 7: route `jellyfin.pixelpeak.test` (nog zonder Authentik)

**Wat:** `traefik/dynamic/jellyfin.yml`:
- de router `jellyfin` (`web-lab` + `web-ts`, ``Host(`jellyfin.pixelpeak.test`)``, middleware `security-headers`);
- de service `http://10.20.27.192:8096` met `passHostHeader: true` en een Traefik-healthcheck op `/health` (elke 30 s, timeout 5 s);
- WebSockets en de forwarded headers (`X-Forwarded-For`/`-Proto`) ondersteunt Traefik standaard.

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `curl.exe -s http://jellyfin.pixelpeak.test/health` (Tailscale) | `Healthy` | `Healthy` | PASS |
| `curl.exe -sI -H "Host: jellyfin.pixelpeak.test" http://10.20.27.191/web/` (lab) | 200 + security headers, geen `Server` | `200 OK`, de 4 security headers, geen `Server: Kestrel` | PASS |
| WebSocket in de browser (F12 → Network → WS) | `101 Switching Protocols` | `ws://jellyfin.pixelpeak.test/socket?...` → `101 Switching Protocols` | PASS |
| afspelen via Traefik | speelt af | het testbestand speelt af in de browser | PASS |
| direct play (Playback Info) | direct play, geen transcoding | *(nog te controleren bij de JEL-01-test)* | – |

**Voor de teammate:** in Jellyfin → Dashboard → Networking → **Known proxies** = `10.20.27.191`. Anders ziet Jellyfin elke gebruiker als 10.20.27.191 (verkeerde logs en "LAN"-detectie).

**Kleine waarneming:** het `101`-antwoord van de WebSocket bevat nog `Server: Kestrel`. De headers-middleware werkt op gewone HTTP-antwoorden, en de upgrade-respons wordt doorgegeven. Laag risico (geen versienummer), genoteerd.

## 2026-12-03 – INCIDENT: Jellyfin-sessietoken in URL, browserscreenshot en Traefik-access-log

> Kandidaat voor het verplichte incidentrapport (§9). Het token zelf wordt hier bewust **niet** herhaald (§10).

**Ontdekking:**
- Bij de WebSocket-test toonde het browserscreenshot de URL `ws://jellyfin.pixelpeak.test/socket?api_key=<token>&deviceId=...`.
- `api_key` is het sessietoken van Jellyfin. Wie het heeft, kan zonder wachtwoord als die gebruiker handelen.
- Het screenshot was al gedeeld in een chatgesprek.

**Impactanalyse:**
- `sudo docker compose logs traefik 2>&1 | grep -c 'api_key='` gaf **5**. Het token stond ook in de **access log van Traefik**.
- Oorzaak: de standaard CLF-access-log schrijft de volledige URL inclusief de query. De eerdere instelling `fields.headers.defaultMode: drop` geldt alleen voor headers, en alleen in JSON-formaat (een verkeerde aanname bij het ontwerp).
- Bij de telling werd het token bewust niet getoond (`grep -c`), om het niet opnieuw bloot te stellen.

**Inperking en herstel:**
1. **Het token intrekken:** uitgelogd in Jellyfin (bevestigd), waarna de volgende login een nieuw token gaf. Extra: het apparaat ook verwijderen via Dashboard → Devices (teammate).
2. **De oorzaak wegnemen** in `traefik/traefik.yml`:
   ```yaml
   accessLog:
     format: json
     fields:
       defaultMode: keep
       names:
         RequestPath: drop      # pad + query niet loggen (tokens in URL)
       headers:
         defaultMode: drop      # geen headers (cookies, Authorization)
   ```
3. **De bestaande logs wissen:** `sudo docker compose up -d --force-recreate traefik`. Een nieuwe container betekent een nieuw logbestand; het oude logbestand met de tokens is verwijderd.
4. Het screenshot wordt niet in het dossier gebruikt, tenzij het token volledig onleesbaar gemaakt is.

**Verificatie:**

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `grep -c 'api_key='` na het opnieuw aanmaken + een nieuwe Jellyfin-sessie | 0 | 0 | PASS |
| `grep -c '"RequestPath"'` | 0 | 0 | PASS |
| een logregel bevat nog bruikbare velden | `RouterName`, `entryPointName`, `ServiceName`, status | `"RouterName":"jellyfin@file"`, `"ServiceName":"jellyfin@file"`, `"entryPointName":"web-ts"`, `ClientHost`, `RequestHost`, `DownstreamStatus` | PASS |

**Afweging:** zonder `RequestPath` is het exacte pad niet meer zichtbaar in de Traefik-log. Voor routeproblemen volstaan de router, de service, de host en de status (§6.5). Het pad is nog te vinden in de logs van de backend zelf.

**Lessen:**
- Applicaties zetten soms tokens in URL's. Een access log is dan een opslag van geheimen.
- Een logconfiguratie verifiëren met een **echte** gevoelige aanvraag, niet alleen aannemen dat ze werkt.
- Bij een gelekt geheim: eerst intrekken, dan de oorzaak wegnemen, dan bestaande kopieën opruimen, dan documenteren (§10).

## 2026-12-03 – Traefik, stap 10: dashboard niet onbeveiligd bereikbaar (PRX-03, deel)

**Ontwerp:**
- Het dashboard hangt alleen aan het entrypoint `traefik` op `127.0.0.1:8090`, via de router `dashboard` (`api@internal`).
- Er is geen `api.insecure`.
- Het entrypoint luistert alleen op loopback, en de firewall laat 8090 niet toe.
- IT bereikt het via een **SSH-tunnel**: SSH-authenticatie met `AllowUsers student`, en het verkeer is versleuteld.

| Test | Commando (laptop) | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| lab → 8090 | `Test-NetConnection 10.20.27.191 -Port 8090` | False | False (ping True) | PASS |
| Tailscale → 8090 | `Test-NetConnection 100.79.247.2 -Port 8090` | False | False (ping True) | PASS |
| dashboardpad via een publiek entrypoint | `curl.exe ... -H "Host: jellyfin.pixelpeak.test" http://10.20.27.191/dashboard/` | niet het dashboard | `404`: de aanvraag ging naar de router `jellyfin`, en het dashboard is niet gekoppeld aan `web-lab`/`web-ts` | PASS |
| IT via een SSH-tunnel | `ssh -L 8090:127.0.0.1:8090 student@10.20.27.191` → `http://localhost:8090/dashboard/` | dashboard zichtbaar | Traefik 3.8.0-dashboard: entrypoints `traefik` 127.0.0.1:8090, `web-lab` 10.20.27.191:80, `web-ts` 100.79.247.2:80. HTTP-routers 4, services 6, middlewares 1, alle **Success 100 %**, 0 warnings en 0 errors | PASS |

**Waarneming:** de eerste SSH-poging gaf `Connection closed by 10.20.27.191 port 22`. Het wachtwoord was waarschijnlijk niet binnen de `LoginGraceTime 30` ingetypt: de SSH-hardening werkt in de praktijk.

## 2026-12-07 – Padanalyse, stap 1: laptop (thuis) → de drie VM's

**Context:** de laptop zit **thuis** (een gewoon thuisnetwerk achter de NAT-router van de provider) en gebruikt het beheerderprofiel `aa03` (`<tailnet>`). De VM's staan in het lab van VIVES, achter de NAT van de school. Er zijn dus **twee NAT's** tussen beide kanten.

**`tailscale netcheck` (laptop):**

| Veld | Waarde | Betekenis |
|---|---|---|
| UDP | true | UDP naar buiten werkt, dus een direct pad is mogelijk |
| IPv4 / IPv6 | yes / yes | het publieke adres is zichtbaar (niet genoteerd: privacy) |
| MappingVariesByDestIP | false | "makkelijke" NAT (endpoint-independent): de externe poort blijft dezelfde per bestemming, dus hole punching lukt |
| PortMapping | (leeg) | de thuisrouter biedt geen UPnP/NAT-PMP/PCP aan. Dat is niet nodig, want hole punching volstaat |
| Nearest DERP | Amsterdam (ams, 25,6 ms) | de dichtstbijzijnde relay, gebruikt als terugvaloptie |

**`tailscale ping` (laptop → VM):**

| Doel | Eerste pongs | Daarna | Latency DERP → direct |
|---|---|---|---|
| edge01 100.79.247.2 | 2× timeout, dan `via DERP(lhr)` | `via <publiek-IP-school>:1358` | 43 ms → **18 ms** |
| game01 100.84.147.116 | `via DERP(ams)` | `via <publiek-IP-school>:1359` | ±37 ms → **20 ms** |
| media01 100.95.194.38 | `via DERP(ams)` | `via <publiek-IP-school>:1357` | ±43 ms → **31 ms** |

**Interpretatie:**
- Tailscale start **altijd via DERP**, zodat er meteen verbinding is. Ondertussen probeert het **NAT traversal** (hole punching): beide kanten sturen tegelijk UDP naar elkaars publieke endpoint. Daarna schakelt het over naar een **direct pad**, en de latency halveert ongeveer.
- De drie VM's zitten achter **hetzelfde publieke IP** van de school, maar krijgen elk een **eigen externe poort** (1357/1358/1359). Zo onderscheidt de NAT van de school ze.
- edge01 gebruikte eerst **DERP(lhr)**, de andere twee **DERP(ams)**: elke node heeft een eigen home-DERP, en het verkeer via de relay loopt over de home-DERP van de peer. De eerste twee timeouts naar edge01 waren de opstart van die relayverbinding; daarna was er antwoord.
- Een direct pad is mogelijk dankzij udp/41641, open in `pp_host` op alle VM's, en dankzij de "makkelijke" NAT thuis.
- **Privacy (§10):** het publieke thuis-IP en het publieke IP van de school zijn niet in de werklog of het dossier opgenomen (plaatshouder).

**`tailscale status` (laptop):**
- Zonder recent verkeer staat er bij elke peer `-` (idle): Tailscale toont het pad pas bij een actieve verbinding.
- Na `tailscale ping -c 1` naar elke VM:

| Peer | Status |
|---|---|
| edge01 | `active; direct <publiek-IP-school>:1358` |
| game01 | `active; direct <publiek-IP-school>:1359` |
| media01 | `active; direct <publiek-IP-school>:1357` |

**Zichtbaarheid vanaf de beheerderlaptop (`group:it-admins`):** de laptop ziet alleen edge01, game01 en media01. De playtesterlaptop (100.123.214.111) en eventuele toestellen van andere gebruikers zijn **niet zichtbaar**: er bestaat geen grant tussen beide, dus Tailscale filtert ze uit de netmap (visibility filtering).

**`tailscale netcheck` op `edge01` (de schoolkant):**

| Veld | Waarde | Betekenis |
|---|---|---|
| gateway / eigen IP | 10.20.0.1 / 10.20.27.191 | de lab-gateway doet de NAT naar het publieke IP van de school |
| UDP | true | UDP naar buiten mag ook vanuit het lab |
| IPv4 / IPv6 | yes (<publiek-IP-school>) / **no** ("OS has support") | het lab heeft geen publieke IPv6, dus Tailscale gebruikt alleen IPv4 |
| MappingVariesByDestIP | **false** | ook de NAT van de school is "makkelijk" (endpoint-independent) |
| PortMapping | (leeg) | geen UPnP/NAT-PMP/PCP op de schoolgateway |
| Nearest DERP | Amsterdam 16,5 ms (fra 17,4, lhr 17,6) | ams, fra en lhr liggen heel dicht bij elkaar |

**Conclusie padanalyse:**
- **Beide kanten** hebben een makkelijke NAT, en UDP mag naar buiten.
- Hole punching lukt dus. Het pad laptop (thuis) ↔ VM's (lab) is **direct**, met DERP alleen als opstart- en terugvaloptie.
- Zou één kant een "harde" NAT hebben (`MappingVariesByDestIP: true`, bv. een symmetrische NAT), of UDP blokkeren, dan bleef het verkeer via DERP lopen (of via een peer relay). Het blijft dan werken, maar met een hogere latency.

**Kleine waarnemingen:**
- netcheck toont externe poort 33681, de pings 1357–1359. netcheck gebruikt een eigen socket voor de meting; tailscaled zelf luistert op 41641, en de NAT vertaalt die naar 1357–1359.
- edge01 had DERP **lhr** als home, al is ams nu 1 ms sneller. Tailscale wisselt niet van home-DERP bij zo'n klein verschil (hysterese), zodat de relay niet heen en weer springt.

**Status:** padanalyse ✅. Nog te doen: de zichtbaarheidstabel (vanuit de VM's en het playtesterprofiel).

## 2026-12-07 – Zichtbaarheidstabel (visibility filtering), stap 1: `edge01`

**`tailscale status` op `edge01`** (namen vervangen door rollen, §10):

| Peer | Gebruiker | Zichtbaar? | Verklaring |
|---|---|---|---|
| beheerderlaptop 100.94.52.111 | `<beheerder>@github` | ✅ | `group:it-admins` → alle tags tcp/22, en `autogroup:member` → `tag:edge` |
| playtesterlaptop 100.123.214.111 | `<playtester>@gmail.com` | ✅ (offline, 3 dagen niet gezien) | `autogroup:member` → `tag:edge` tcp/80 + 53. Dat profiel is niet actief op de laptop |
| laptop van de teammate | `<teammate>` | ✅ | de teammate is lid van het tailnet, dus `autogroup:member` → `tag:edge` |
| game01 / media01 | (tags) | ❌ | er is **geen grant tussen tags**. De VM's zien elkaar niet over Tailscale |

**Waarnemingen:**
- De teammate staat al als member in het tailnet, met een toestel. Hij zit nog **niet** in `group:it-admins` (gepland).
- Dat de VM's elkaar niet zien over Tailscale is gewenst: een gecompromitteerde node kan via de tailnet niet naar de andere VM's. Het verkeer tussen de VM's (Traefik → media01) loopt bewust over het labnetwerk 10.20.0.0/16, en daar beperkt `DOCKER-USER` (M5) het tot `.191`.

**`tailscale status` op `game01`:**

| Peer | Zichtbaar? | Verklaring |
|---|---|---|
| beheerderlaptop | ✅ | `group:it-admins` → alle tags tcp/22 |
| playtesterlaptop (offline) | ✅ | `group:minecraft` → `tag:game` tcp/25565 |
| laptop van de teammate | ❌ | de teammate zit niet in `group:minecraft` of `group:it-admins` → geen grant naar `tag:game` |
| edge01 / media01 | ❌ | geen grant tussen tags |

**Gevolg:** de teammate is op dit moment een "media-only" member. game01 is voor hem **onzichtbaar**. Dat is al een eerste aanwijzing voor **VPN-03**; de policytest en de live verbindingstest volgen nog.

**`tailscale status` op `media01`:** alleen de **beheerderlaptop** is zichtbaar (`group:it-admins` → tcp/22). De playtester en de teammate zien media01 niet: zij bereiken Jellyfin en de uitnodigingspagina **alleen via `edge01`** (Traefik). Er is geen grant naar `tag:media` voor members.

**Zichtbaarheidsmatrix (Tailscale-netmap, 2026-12-07):**

| ↓ toestel / ziet → | edge01 | game01 | media01 | beheerderlaptop | playtesterlaptop | laptop teammate |
|---|---|---|---|---|---|---|
| **edge01** | – | ❌ | ❌ | ✅ | ✅ | ✅ |
| **game01** | ❌ | – | ❌ | ✅ | ✅ | ❌ |
| **media01** | ❌ | ❌ | – | ✅ | ❌ | ❌ |
| **beheerderlaptop** (`group:it-admins`) | ✅ | ✅ | ✅ | – | ❌ | ❌ |

**Principe:** zichtbaarheid is **symmetrisch** en volgt de grants. Twee nodes zien elkaar alleen als er in minstens één richting een grant tussen beide bestaat. Zo blijft het aanvalsoppervlak klein: wat je niet ziet, kun je niet scannen. Visibility filtering is wel **geen vervanging** voor de grants zelf: die bepalen nog steeds welke poorten bereikbaar zijn.

**Status:** zichtbaarheidstabel ✅. De rijen voor de playtester en de teammate volgen uit de symmetrie (de playtester ziet edge01 + game01, de teammate ziet alleen edge01). Wie dat live wil tonen, voert `tailscale status` uit vanuit het playtesterprofiel (`tailscale switch 4dcc`).

## 2026-12-07 – Wereldkaart, stap 1: ontwerp en nulmeting op `game01`

**Eisen (§6.10, §3.5):**
- een kaart op `game01`, gegenereerd uit de labowereld;
- één beperkte zone en één manuele generatie;
- kaart ≤ 1 GB;
- webcontainer ≤ 256 MB RAM; renderer ≤ 1 vCPU en 1 GB RAM, en hij draait niet tijdens de verdediging;
- de backendpoort alleen bereikbaar vanaf `edge01`;
- de route `map.pixelpeak.test` via Traefik + forward auth (`pp-map-viewers`).

**Ontwerp:**
1. De **BlueMap CLI** rendert de kaart **eenmalig** naar statische webbestanden, terwijl Minecraft **gestopt** is. Twee redenen:
   - het RAM-budget: MC heeft een limiet van 2,5 GB en de renderer 1 GB, op een VM van 3,3 GB;
   - met de server gestopt is de wereld volledig en consistent naar schijf geschreven.
2. **nginx** serveert die bestanden alleen-lezen op `10.20.27.193:8083`. Statische bestanden betekenen weinig aanvalsoppervlak, en er is geen applicatielogica die een identity-header zou vertrouwen.
3. `DOCKER-USER`: 8083 alleen vanaf `10.20.27.191` (MAP-03).
4. Traefik-route, later met forward auth.

**Nulmeting `game01`:**

| Meting | Waarde | Conclusie |
|---|---|---|
| RAM totaal / beschikbaar | 3,3 GiB / 2,3 GiB (geen swap) | MC + renderer tegelijk is te krap → MC stoppen tijdens het renderen |
| Minecraft-container | 755 MiB / limiet 2,5 GiB, CPU 1,4 % (idle) | kan groeien tot ±2,5 GiB bij spelers |
| Schijf `/` | 12 GB, 8,1 GB vrij | ruim genoeg voor een kaart ≤ 1 GB |
| Wereld (`game01_mc-data/_data/world`) | **9,7 MB** | een kleine, weinig verkende wereld → snelle render en een kleine kaart |
| Volumepad | `/var/lib/docker/volumes/game01_mc-data/_data` | wordt alleen-lezen aan de renderer gegeven |

**Versiekeuze renderer:** BlueMap **5.30** (de nieuwste release, 5 dagen oud).
- In de releasetabel staat `bluemap-5.30-cli.jar` voor **Minecraft 1.13.2 – 26.4**: onze serverversie 26.3 valt daarbinnen. Gecontroleerd in de release notes, niet aangenomen.
- 5.30 bevat een geharde webserver. Die gebruiken we niet: nginx serveert de statische uitvoer.
- Target Java 25.

## 2026-12-07 – Wereldkaart, stap 2–7: BlueMap CLI voorbereiden

**Image:** `ghcr.io/bluemap-minecraft/bluemap:v5.30`, digest `sha256:ce950e1cfe7cbeacf4c04cb66420db4116da2c0a19fa42a9e88c3323e168aad7` (content 111 MB, op schijf 448 MB: bevat een Java-runtime).

**Image-inspectie** (geverifieerd in plaats van aangenomen):

| Veld | Waarde | Gevolg |
|---|---|---|
| WorkingDir | `/app` | de mappen zijn `/app/config`, `/app/data`, `/app/web` en de wereld `/app/world` |
| User | leeg (= root) | wij starten hem met `--user "$(id -u):$(id -g)"` (student) |
| Entrypoint | `java -jar cli.jar` | een CLI-taak die stopt na afloop, geen server |
| ExposedPorts | geen | er gaat geen poort open |

**Mappen op de host:** `~/pixelpeak/game01/map/{config,data,web}`.

**Eerste run** (alleen de config aanmaken):

```bash
sudo docker run --rm --name bluemap-render --user "$(id -u):$(id -g)" \
  --cpus 1 --memory 1g --cap-drop ALL --security-opt no-new-privileges \
  -v ~/pixelpeak/game01/map/config:/app/config -v ~/pixelpeak/game01/map/data:/app/data \
  -v ~/pixelpeak/game01/map/web:/app/web \
  -v /var/lib/docker/volumes/game01_mc-data/_data/world:/app/world:ro \
  ghcr.io/bluemap-minecraft/bluemap:v5.30
```

→ `Generated default config files for you, here: /app/config`, gevolgd door de help. Er werd niets gerenderd en er was geen permissiefout, dus `--user` werkt. De limieten `--cpus 1 --memory 1g` zijn de renderlimieten uit §6.10. De wereld is **alleen-lezen** gemount.

**Configwijzigingen:**

| Bestand | Wijziging | Waarom |
|---|---|---|
| `core.conf` | `accept-download: true` | BlueMap downloadt eenmalig de officiële Minecraft-client voor de textures; dit is een bewust akkoord met de EULA van Mojang |
| `core.conf` | `render-thread-count: 1` (standaard, niet gewijzigd) | past bij de limiet van 1 vCPU |
| `maps/nether.conf`, `maps/end.conf` | hernoemd naar `*.conf.disabled` | alleen de overworld: een beperkte scope. BlueMap leest alleen `*.conf`, dus dit is omkeerbaar |
| `maps/overworld.conf` | `render-mask` box: `min-x -512`, `max-x 511`, `min-z -512`, `max-z 511` (y onbeperkt) | een expliciet begrensde zone (§6.10), zodat de kaart niet groeit als iemand verder verkent |

**Waarneming: nieuwe wereldstructuur in Minecraft 26.x.**
- `world/region/` bestaat niet meer. De overworld staat nu in `world/dimensions/minecraft/overworld/{region,entities,poi}/`.
- BlueMap 5.30 leest dit formaat.
- Regionbestanden: `r.-1.-1`, `r.0.-1`, `r.-1.0`, `r.0.0` (elk ±2,2 MB), samen x/z van −512 tot 511. Daarop is de render-mask gekozen.
- Eigenaar `student:student`: de itzg-container schrijft als uid 1000, dezelfde uid als `student`. BlueMap (als student) kan de wereld dus lezen.

## 2026-12-07 – Wereldkaart, stap 8: eenmalige render (Minecraft tijdelijk gestopt)

**Werkwijze:**
1. `sudo docker compose stop minecraft`: een nette stop (`stop_grace_period 60s`), zodat de wereld consistent op schijf staat en het RAM vrijkomt.
2. De render met dezelfde `docker run` als bij de eerste run, met de opties `-g -r -l /app/data/render.log`:
   - `-g`: de webapp genereren;
   - `-r`: eenmalig renderen;
   - `-l`: het logbestand bewaren.
3. `sudo docker compose start minecraft`.

**Resultaat:**

| Meting | Waarde |
|---|---|
| Download van de Minecraft-client | `client.jar` (26.3) van `piston-data.mojang.com` → `data/minecraft-client-26.3.jar` (±8 s) |
| Resources laden | ±15 s |
| Render van de overworld (render-mask ±512) | 15:54:06 → 16:00:54 ≈ **6 min 48 s**, totaal `real 7m24s` |
| Limieten | `--cpus 1`, `--memory 1g`, `render-thread-count 1` |
| Grootte van de kaart (`map/web`) | **16 MB** (limiet 1 GB) ✅ |
| Minecraft na afloop | `Up … (health: starting)` |

**Waarnemingen:**
- De ETA sprong heen en weer (van 24 s naar 4 u naar 14 min), en het percentage maakte sprongen (20 → 46 → 80 %). BlueMap telt het volledige gebied van de render-mask, maar slaat niet-gegenereerde chunks razendsnel over. Het rendert alleen de werkelijk verkende stukken. De ETA is dus geen betrouwbare maat bij een gedeeltelijk verkende wereld.
- `user 0m0.033s` bij `time` meet alleen de `docker`-client op de host. Het eigenlijke werk gebeurt in de container, onder `dockerd`/`containerd`. Wie het CPU-gebruik wil meten, gebruikt `docker stats` tijdens de render.
- **Niet in Git:** `map/data/` bevat de Minecraft-client van Mojang (auteursrechtelijk beschermd, bovendien groot) en `map/web/` is gegenereerde uitvoer. Alleen `map/config/` hoort in de repo.
- De downtime van Minecraft was ±8 minuten: aanvaardbaar voor een manuele generatie in een lab, en conform de eis dat de renderer niet tijdens normaal gebruik draait.

## 2026-12-07 – Wereldkaart, stap 9–11: webserver voor de statische kaart

**Inhoud van `map/web`:**
- `index.html`, `assets/`, `lang/` (30 × `.conf`) en `settings.json`;
- `maps/overworld/` met `tiles/0/…/*.prbm.gz` en `textures.json.gz` (65 × `.gz`), `tiles/1+/…/*.png` (29 ×) en `rstate/*.tiles.dat` (12 ×);
- `sql.php`.

Volgens de [BlueMap-wiki (external webserver, FILE storage)](https://bluemap.bluecolored.de/wiki/webserver/ExternalWebserversFile.html):
- de hires-tegels staan alleen gecomprimeerd op schijf → `gzip_static always`;
- ontbrekende tegels → 204;
- `live/` is alleen nodig voor live markers (die gebruiken we niet).

**Imagekeuze:** `nginxinc/nginx-unprivileged:1.29.8-alpine`.
- `User=101`, poort 8080: geen root en geen capabilities nodig, dus `read_only` + `cap_drop: ALL` werken.
- `nginx -v` → 1.29.8. De tags `1.29-alpine` en `1.29.8-alpine` hebben hetzelfde ID `0c79d56aee56` (digest `sha256:0c79d56a…7fbe6`), dus we pinnen op de exacte versietag.

**`map/nginx/map.conf`:**

```nginx
server {
    listen 8080;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;
    server_tokens off;

    location = /sql.php { return 404; }

    location /maps/ {
        gzip_static always;

        location ~* ^/maps/[^/]+/rstate/ { return 404; }
        location ~* ^/maps/[^/]+/tiles/  { error_page 404 = @empty; }
        location ~* ^/maps/[^/]+/live/   { return 204; }
    }

    location @empty { return 204; }
}
```

**Waarom:**
- `server_tokens off`: geen versie in headers of foutpagina's;
- `sql.php` en `rstate/` worden niet uitgeserveerd: ze zijn niet nodig voor de browser, dus minimale blootstelling;
- `live/` → 204: er is geen live data (§6.10).

**Syntaxtest:** `nginx -t` in een `--read-only`-container met `--tmpfs /tmp` → `syntax is ok` / `test is successful`. De melding `10-listen-on-ipv6-by-default.sh: can not modify … (read-only file system?)` is verwacht: het entrypoint mag de config niet aanpassen, en dat is precies de bedoeling.

## 2026-12-07 – Wereldkaart, stap 12–13: service `map-web` in de compose van game01

**Toegevoegd onder `services:`** in `~/pixelpeak/game01/compose.yml` (back-up `compose.yml.bak-map`; met `awk` ingevoegd vóór de bovenste `volumes:`; `diff` toont alleen de nieuwe regels; `docker compose config --quiet` → OK):

```yaml
  map-web:
    image: nginxinc/nginx-unprivileged:1.29.8-alpine
    container_name: map-web
    restart: unless-stopped
    ports:
      - "10.20.27.193:8083:8080"
    volumes:
      - ./map/web:/usr/share/nginx/html:ro
      - ./map/nginx/map.conf:/etc/nginx/conf.d/default.conf:ro
    read_only: true
    tmpfs:
      - /tmp
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    mem_limit: 256m
    cpus: 0.25
    healthcheck:
      test: ["CMD", "wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/"]
      interval: 30s
      timeout: 5s
      retries: 3
```

**Ontwerpkeuzes:**
- in hetzelfde Compose-project als Minecraft: geen orphans en geen verwarring over de projectnaam;
- alleen gebonden op het labadres;
- de limiet van 256 MB uit §6.10.

**Start:** `sudo docker compose up -d map-web`. Minecraft bleef ongemoeid (`Up 4 minutes (healthy)`). `ss` toont `10.20.27.193:8083` (docker-proxy): **niet** op `0.0.0.0`.

**Lokale functionele tests (op game01):**

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `GET /` | 200 | 200, 1650 B | PASS |
| echte tegel `maps/overworld/tiles/0/x3/z2.prbm` | 200 + `Content-Encoding: gzip`, `Server` zonder versie | `HTTP/1.1 200 OK`, `Content-Encoding: gzip`, `Server: nginx` | PASS |
| lege tegel `x999/z999.prbm` | 204 | 204 | PASS |
| `rstate/…tiles.dat` | 404 | 404 | PASS |
| `sql.php` | 404 | 404 | PASS |
| `live/players.json` | 204 | 204 | PASS |

## 2026-12-07 – Wereldkaart, stap 14: `DOCKER-USER` op game01, de kaartbackend alleen vanaf edge01 (MAP-03)

**Probleem:** een gepubliceerde Docker-poort gaat via DNAT naar de FORWARD-chain en omzeilt dus de input-chain van `pp_host`.

**Voormeting:** `Test-NetConnection 10.20.27.193 -Port 8083` vanaf de laptop via NetBird (`InterfaceAlias wt0`, bron 100.78.97.64) → **True**. De backend was rechtstreeks bereikbaar, zonder Traefik.

**Controle van de omgeving:**
- `iptables v1.8.11 (nf_tables)`;
- `DOCKER-USER` was leeg;
- FORWARD (policy DROP): 1 `DOCKER-USER`, 2 `DOCKER-FORWARD`, 3 `ts-forward`. Eigen regels in `DOCKER-USER` worden dus als eerste geëvalueerd.

**Script `/usr/local/sbin/pp-docker-user.sh`** (chmod 750):

```sh
#!/bin/sh
# PixelPeak game01 - DOCKER-USER (MAP-03)
# Kaartbackend 10.20.27.193:8083 alleen bereikbaar vanaf edge01 (10.20.27.191).
set -eu
IPT=/usr/sbin/iptables
$IPT -N PP-GAME01 2>/dev/null || $IPT -F PP-GAME01
$IPT -A PP-GAME01 -p tcp -m conntrack --ctstate NEW --ctorigdst 10.20.27.193 --ctorigdstport 8083 ! -s 10.20.27.191 -m limit --limit 5/min -j LOG --log-prefix "pp-map-drop: "
$IPT -A PP-GAME01 -p tcp -m conntrack --ctstate NEW --ctorigdst 10.20.27.193 --ctorigdstport 8083 ! -s 10.20.27.191 -j DROP
$IPT -C DOCKER-USER -j PP-GAME01 2>/dev/null || $IPT -I DOCKER-USER 1 -j PP-GAME01
```

**Unit `/etc/systemd/system/pp-docker-user.service`:**
- `Type=oneshot`, `RemainAfterExit=yes`;
- `After=`, `Requires=` en `PartOf=docker.service`, `WantedBy=docker.service`;
- `enable --now` → `active (exited)`, status 0/SUCCESS.

**Ontwerpkeuzes:**
- **Een eigen chain `PP-GAME01`:** het script leegt en vult alleen zijn eigen chain, dus het is idempotent en raakt de regels van Docker en Tailscale niet.
- **`--ctorigdst`/`--ctorigdstport`:** in FORWARD is de DNAT al gebeurd. Het log toont `DST=172.18.0.3 DPT=8080` (het containeradres en de containerpoort), dus er moet gematcht worden op de **oorspronkelijke** bestemming 10.20.27.193:8083.
- **`--ctstate NEW`:** zonder deze optie zouden ook de antwoordpakketten van de container (bron = container-IP) matchen, en zou Traefik geblokkeerd worden.
- **LOG met `limit 5/min`:** bewijs en troubleshooting, zonder dat een scan de log kan overspoelen.
- **De systemd-unit:** handmatige `iptables`-regels verdwijnen bij een reboot. Met `WantedBy`/`PartOf=docker.service` draait het script na elke (her)start van Docker opnieuw.

**Tests:**

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| laptop (NetBird) → `10.20.27.193:8083` | False | **False**, ping True (de VM is bereikbaar, alleen de poort is dicht) | PASS |
| laptop → `10.20.27.193:25565` (Minecraft) | True | True: de regel raakt alleen 8083 | PASS |
| edge01 → `curl http://10.20.27.193:8083/` | 200 | **200** | PASS |
| tellers `PP-GAME01` | > 0 | LOG 5 pkts, DROP 5 pkts (260 B): SYN-herhalingen van Test-NetConnection | PASS |
| kernellog | `pp-map-drop:` met de bron | `IN=ens18 OUT=br-b02f4b1ebc47 SRC=10.21.2.100 DST=172.18.0.3 DPT=8080 … SYN` | PASS |
| idempotentie (script opnieuw draaien) | 3 regels in `PP-GAME01`, 1 sprong | `3` en `1` | PASS |

**Waarneming:**
- De laptop komt via NetBird binnen, maar op game01 verschijnt de bron als **10.21.2.100**: het routingpunt van het lab-VPN doet NAT.
- De `DST=172.18.0.3 DPT=8080` in het log bewijst zichtbaar dat de DNAT plaatsvindt vóór FORWARD. Daarom ziet `pp_host` (input) dit verkeer niet.

**Status MAP-03 (netwerkdeel):** ✅ de backend is niet rechtstreeks bereikbaar. Het deel "vertrouwt geen aangeleverde identity-header" volgt na forward auth: nginx serveert alleen statische bestanden en leest geen headers voor toegangsbeslissingen.

## 2026-12-07 – Wereldkaart, stap 15–16: Traefik-route `map.pixelpeak.test` (nog zonder Authentik)

**`~/pixelpeak/edge01/traefik/dynamic/map.yml`:**

```yaml
http:
  routers:
    map:
      rule: "Host(`map.pixelpeak.test`)"
      entryPoints:
        - web-lab
        - web-ts
      middlewares:
        - security-headers
      service: map
  services:
    map:
      loadBalancer:
        servers:
          - url: "http://10.20.27.193:8083"
        healthCheck:
          path: /
          interval: 30s
          timeout: 5s
```

De file provider met `watch` las het bestand in zonder herstart, en er stonden geen fouten in `docker logs traefik`.

**Tests (laptop, beheerderprofiel):**

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `Resolve-DnsName map.pixelpeak.test` | 100.79.247.2 | 100.79.247.2 (+ de SOA in authority) | PASS |
| `http://map.pixelpeak.test/` (web-ts) | 200 | 200, 1650 B | PASS |
| `-H "Host: map.pixelpeak.test" http://10.20.27.191/` (web-lab, via NetBird) | 200 | 200, 1650 B | PASS |
| security headers | X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy; geen `Server` | alle vier aanwezig, geen `Server`-header | PASS |
| tegel zonder `Accept-Encoding` | 200 | 200, **1 191 168 B**, zonder `Content-Encoding` | PASS (zie hieronder) |
| tegel met `Accept-Encoding: gzip` | 200 + `Content-Encoding: gzip` | 200, **77 562 B**, `Content-Encoding: gzip` | PASS |

**Waarneming (hypothese getest):**
- Rechtstreeks op nginx kwam de tegel altijd gecomprimeerd (`gzip_static always`). Via Traefik krijgt een client **zonder** `Accept-Encoding` de **uitgepakte** versie (1,19 MB). Een client **met** gzip-ondersteuning, zoals elke browser, krijgt de gecomprimeerde versie (77,5 KB, ±15× kleiner).
- Conclusie: de proxyketen respecteert de onderhandeling over de content-encoding. Dat is correct HTTP-gedrag, geen fout.

**Tijdelijk risico (gedocumenteerd):** de route heeft nog **geen forward auth**. Elk tailnetlid en elke labgebruiker kan de kaart nu zien. Er zijn geen gevoelige gegevens (een kaart van een testwereld), en dit wordt opgelost met Authentik forward auth + `pp-map-viewers` (MAP-01/02).

**Browser:** de kaart is zichtbaar op `http://map.pixelpeak.test`, maar klein.
- BlueMap rendert alleen bestaande chunks.
- Chunks ontstaan pas in de buurt van spelers (view-distance 6 ≈ 96 blokken), en er is weinig verkend (de wereld is 9,7 MB).
- Volgens §6.10 volstaat een beperkte, verkende zone.

## 2026-12-07 – Reboottest `game01`

**Werkwijze:** `sudo reboot`, opnieuw inloggen na ±1 minuut, en zonder enige manuele actie controleren.

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| containers | `map-web` en `minecraft` vanzelf terug | beide `Up` na ±25 s. `map-web` healthy na ±50 s, Minecraft daarna (de wereld laden duurt langer) | PASS |
| services | `docker`, `nftables`, `tailscaled`, `pp-docker-user` active | alle vier `active` | PASS |
| `DOCKER-USER` | sprong naar `PP-GAME01` met LOG + DROP | aanwezig, door `pp-docker-user.service` | PASS |
| Tailscale-IP | 100.84.147.116 | 100.84.147.116 | PASS |
| laptop → 8083 | False | False (ping True) | PASS |
| laptop → 25565 | True | True | PASS |
| edge01 → 8083 | 200 | 200 | PASS |

**Conclusie:** alle diensten en de `DOCKER-USER`-afscherming komen na een reboot vanzelf terug. Zonder de systemd-unit zou `DOCKER-USER` na de reboot leeg zijn geweest en zou de backend weer open staan.

## 2026-12-07 – Reboottest `edge01`

**Risico vooraf:** CoreDNS en Traefik binden op het Tailscale-IP 100.79.247.2. Als Docker sneller opstart dan `tailscaled` het IP toekent, faalt die bind.

**Voorcontrole:** `restart: unless-stopped` bij `dns` en `traefik`; `docker`, `nftables` en `tailscaled` staan op `enabled`.

**Na `sudo reboot`** (up 1 min):

| Controle | Werkelijk | Status |
|---|---|---|
| containers | `traefik` Up 49 s (healthy), `dns` Up 49 s | PASS |
| herstarts | `dns restarts=0`, `traefik restarts=0`: de eerste start lukte meteen | PASS |
| sockets | 53/udp + 53/tcp op 10.20.27.191 **en** 100.79.247.2 (coredns); 80/tcp op beide (traefik); 8090 op 127.0.0.1 | PASS |
| logs CoreDNS | `pixelpeak.test.:53 on 100.79.247.2` en `… on 10.20.27.191`, CoreDNS-1.15.0, geen fouten | PASS |
| logs Traefik | geen `error`/`bind`-regels | PASS |
| Tailscale-IP | 100.79.247.2 | PASS |

**Restrisico (gedocumenteerd):**
- Deze keer was het Tailscale-IP er al op tijd (restarts=0), maar die volgorde is **niet gegarandeerd**.
- CoreDNS zou bij een bindfout stoppen, en dan herstart `unless-stopped` hem.
- Traefik start bij een mislukte bind waarschijnlijk door **zonder** het entrypoint `web-ts`; dan helpt de restart policy niet.
- **Opgelost op dezelfde dag**, met `net.ipv4.ip_nonlocal_bind=1`; zie de sectie hieronder. (Het alternatief, een systemd-drop-in `After=tailscaled.service`, garandeert niet dat het IP al is toegekend als tailscaled "started" is.)
- Bij twijfel na een reboot: `sudo ss -tlnp | grep ':80 '` en eventueel `sudo docker restart traefik dns`.

## 2026-12-07 – edge01: `ip_nonlocal_bind`, binden op het Tailscale-IP onafhankelijk van de opstartvolgorde

**Maatregel:**
- `/etc/sysctl.d/90-pixelpeak-nonlocal-bind.conf` met `net.ipv4.ip_nonlocal_bind = 1`;
- meteen toegepast met `sudo sysctl -p …`;
- `/proc/sys/net/ipv4/ip_nonlocal_bind` → `1`.
- Bij elke boot wordt het bestand opnieuw ingelezen.
- Het geldt ook voor Traefik en CoreDNS, want die draaien met `network_mode: host` (de netwerknamespace van de host).

**Waarom veilig:**
- Het laat alleen toe dat een proces *luistert* op een adres dat (nog) niet aan de host hangt.
- Er komt pas verkeer binnen als het adres echt toegekend is.
- Er gaat geen poort extra open: `pp_host` en de Tailscale-policy blijven ongewijzigd gelden.

**Bewijs (een trage Tailscale bij de boot nagebootst):**

| Stap | Resultaat |
|---|---|
| `sudo systemctl stop tailscaled` | `Device "tailscale0" does not exist` |
| `sudo docker restart traefik dns` | beide `Up` |
| `ss -tulnp` | **`100.79.247.2:80` (traefik) en `100.79.247.2:53` tcp+udp (coredns) luisteren**, terwijl het adres niet bestaat |
| `sudo systemctl start tailscaled` | `tailscale ip -4` → 100.79.247.2 |
| laptop → `http://map.pixelpeak.test/` (zonder Traefik te herstarten) | **200** |

**Waarneming:**
- Bij het stoppen en starten van tailscaled wordt `tailscale0` verwijderd en opnieuw aangemaakt, met een nieuwe interface-index.
- De `pp_host`-regels gebruiken `iifname "tailscale0"` (matchen op naam), en niet `iif` (index), en blijven daardoor werken.

**Status:** het restrisico uit de reboottest is weggenomen. ✅

**Van buitenaf (laptop):** `http://map.pixelpeak.test/` via de tailnet → 200 (de naam werd dus via Split DNS en CoreDNS opgelost), en `-H "Host: map.pixelpeak.test" http://10.20.27.191/` via het lab → 200. **Reboottest edge01: PASS.**

De melding `maxprocs: Updating GOMAXPROCS=1` komt door de CPU-limiet `cpus: 0.25`: Go gebruikt dan het minimum van 1 thread. Dat is normaal.

## 2026-12-07 – Tailscale: teammate in `group:it-admins` + VPN-03 (policytest)

**Rol in de console:** de teammate heeft de rol **Admin**. Dat is een bewuste keuze: in het duo is hij mede-eigenaar van het project.
- **Risico:** een Admin kan de policy wijzigen, gebruikers uitnodigen en nodes verwijderen.
- **Maatregelen:**
  - alleen de twee teamleden zijn Admin; testidentiteiten (de playtester) blijven Member;
  - policywijzigingen staan in de Configuration audit log van Tailscale;
  - MFA op de identity provider van beide beheerders.
- **De rol geeft geen netwerktoegang:** SSH komt alleen via `group:it-admins` in de policy.

**Policywijzigingen** (opgeslagen; Tailscale voerde alle tests uit bij het opslaan → geaccepteerd):

| # | Wijziging |
|---|---|
| 1 | `"group:it-admins": ["<beheerder>@github", "<teammate>@gmail.com"]` |
| 2 | nieuwe test `src: <teammate>@gmail.com`: accept `tag:edge:80`, `tag:edge:53`, `tag:edge:22`, `tag:media:22`, `tag:game:22`; deny `tag:game:25565`, `tag:game:25575`, `tag:game:8083`, `tag:media:8096` |
| 3 | beheerdertest: `tag:game:8083` toegevoegd aan deny |

**Resultaten:**
- **VPN-03 (policyniveau): PASS.** Een gebruiker die niet in `group:minecraft` zit (de teammate), krijgt geen `tag:game:25565`, ook niet als IT-admin. `group:it-admins` krijgt alleen tcp/22 (least privilege).
- **MAP-03 op de Tailscale-laag: PASS.** Ook beheerders bereiken de kaartbackend 8083 niet via de tailnet. De enige weg is edge01 → het labnetwerk → `DOCKER-USER`.

**Nog te doen (met de teammate online):**
- live: `Test-NetConnection 100.84.147.116 -Port 25565` vanaf zijn laptop → False;
- `ssh student@100.84.147.116` → login-prompt;
- `tailscale status` op game01 en media01 toont nu ook zijn toestel, want er is een grant (tcp/22). De zichtbaarheidsmatrix wordt daarop bijgewerkt.

## 2026-12-08 – Controle `media01` (gebouwd door de teammate): Authentik, netwerken en poorten

**Context:**
- De teammate rapporteerde M0, M1, M2 en M4 als klaar (zijn persoonlijke werkoverzicht).
- Tibo controleerde dat met **alleen-lezen**-commando's op media01. Afspraak: op de VM van de ander worden enkel leescommando's uitgevoerd, tenzij anders afgesproken.

**Containers:**

| Container | Image | Status | Gepubliceerd |
|---|---|---|---|
| authentik-server | `ghcr.io/goauthentik/server:2025.10.0` | healthy | `10.20.27.192:9000`, `10.20.27.192:9443` |
| authentik-worker | zelfde image (worker-commando) | healthy | – |
| postgresql | `postgres:17-alpine` | healthy | **niet** (alleen `5432/tcp` intern) |
| redis | `redis:7-alpine` | healthy | **niet** (alleen `6379/tcp` intern) |
| join-page | `nginx:1.29-alpine` | healthy | `10.20.27.192:8081->80` |
| jellyfin | `jellyfin/jellyfin:10.11.3` | healthy | `10.20.27.192:8096` |

**Listeners (`ss -tlnp`):** alleen 8081, 8096, 9000 en 9443 op `10.20.27.192`. **Geen 5432 en geen 6379** op de host ✅ (deel PRX-03: database niet bereikbaar).

**Docker-netwerken:**

| Netwerk | internal | Leden |
|---|---|---|
| `pixelpeak-authentik_authentik-db` | **true** | postgresql, authentik-server, authentik-worker |
| `pixelpeak-authentik_authentik-app` | false | authentik-server, authentik-worker, redis |
| `pixelpeak-authentik_authentik-outpost` | false | authentik-server |
| `pixelpeak_default` | false | jellyfin |
| `join-page_default` | false | join-page |

→ **Netwerkscheiding aangetoond:**
- PostgreSQL zit alleen in een **internal** netwerk, samen met de Authentik-server en -worker ("alleen Authentik bereikt PostgreSQL", §6.3);
- Jellyfin en de join-pagina zitten in eigen netwerken, gescheiden van Authentik.

**Open punten (teammate):**
- **9443** wordt gepubliceerd maar is niet nodig: Traefik praat http met 9000. Weghalen.
- **Redis:** nagaan in de release notes van 2025.10 of Redis nog nodig is; zo niet, verwijderen.
- **De secrets die in een chat gedeeld zijn** (PostgreSQL/Authentik): vóór de indiening vervangen. Het PostgreSQL-wachtwoord moet in de database **en** in `.env` worden gewijzigd.
- `.env` op `600` in plaats van `640 root:student`.
- **M5 `DOCKER-USER`:** 9000, 9443, 8096 en 8081 zijn nu nog rechtstreeks bereikbaar vanuit het lab.
- `AUTHENTIK_LISTEN__TRUSTED_PROXY_CIDRS` beperken tot `10.20.27.191/32`. Standaard vertrouwt Authentik `X-Forwarded-*`-headers van alle privéranges (10.0.0.0/8), en dus van elke labclient die rechtstreeks op 9000 komt.
- `nginx:1.29-alpine` vastpinnen.

## 2026-12-08 – M3, stap 1: Traefik-route `auth.pixelpeak.test`

**`~/pixelpeak/edge01/traefik/dynamic/auth.yml`:**

```yaml
http:
  routers:
    auth:
      rule: "Host(`auth.pixelpeak.test`)"
      entryPoints:
        - web-lab
        - web-ts
      middlewares:
        - security-headers
      service: auth
  services:
    auth:
      loadBalancer:
        servers:
          - url: "http://10.20.27.192:9000"
        healthCheck:
          path: /-/health/live/
          interval: 30s
          timeout: 5s
```

**Tests:**

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| edge01 → `-H Host: auth…` `/-/health/live/` | 2xx | 200 | PASS |
| edge01 → `/` | 302 naar de loginflow | 302. `%{redirect_url}` toonde `http://10.20.27.191/flows/…` | zie hieronder |
| laptop → `curl.exe -sI http://auth.pixelpeak.test/` | 302, `Location` relatief of met de juiste host | `302 Found`, **`Location: /flows/-/default/authentication/?next=/`**, `X-Frame-Options: DENY` | PASS |

**Waarneming (hypothese getest):**
- Het "verkeerde" doorstuuradres `10.20.27.191` in de eerste test kwam van curl zelf: `%{redirect_url}` vult een **relatieve** `Location` aan met het adres waarnaar curl verbinding maakte (het IP, want de hostnaam zat alleen in een header).
- Authentik stuurt een relatieve redirect, dus de hostnaam blijft in de browser altijd `auth.pixelpeak.test`.
- De security-headers-middleware werkt ook op deze route.

## 2026-12-08 – M3, stap 2–3: enrollmentflow `pp-enrollment` in Authentik (door Tibo)

**Taakverdeling:**
- M3 (enrollment) is overgenomen door Tibo; de teammate doet M5 en de adminapp.
- Tibo heeft een eigen admin-account in Authentik: geen gedeelde accounts (§6.4).

**Vertrekpunt:**
- In Authentik 2025.10 bestond alleen `default-source-enrollment` (voor externe bronnen).
- Het voorbeeld "Invitation-based Enrollment" stond niet in de lijst met blauwdrukken en niet als lokaal pad.
- Daarom is de flow manueel opgebouwd. Elke stap is daardoor bewust gekozen en uitlegbaar.

**Flow:**
- naam `PixelPeak enrollment`, slug **`pp-enrollment`**, titel "Registreren voor de PixelPeak-playtest";
- aanduiding **Inschrijving**, authenticatie **Require no authentication**: alleen niet-ingelogde bezoekers, dus een ingelogde gebruiker kan geen tweede account maken;
- het gedrag (MESSAGE_CONTINUE, policy engine ANY) staat op de standaardwaarde.

**Fase-bindingen:**

| Volgorde | Fase | Type | Belangrijkste instelling | Waarom |
|---|---|---|---|---|
| 10 | `pp-enrollment-invitation` | Uitnodigingsstadium | **Doorgaan met flow zonder uitnodiging: UIT** | zonder geldige uitnodiging stopt de flow (IAM-04) |
| 20 | `pp-enrollment-prompt` | Promptstadium | velden `username`, `name`, `email`, `password`, `password_repeat`; **geen validatiebeleid** | hergebruik van de meegeleverde promptvelden. Authentik vergelijkt `password`/`password_repeat` zelf |
| 30 | `pp-enrollment-user-write` | Gebruikersschrijffase | **Maak altijd nieuwe gebruikers aan**, niet inactief, type **Intern**, **groep `pp-pending-players`** | elk nieuw account komt automatisch en uitsluitend in de pendinggroep: registratie ≠ toelating (IAM-03/05) |
| 40 | `pp-enrollment-login` | Inlogstadium voor gebruikers | standaard | de kandidaat is na de registratie meteen ingelogd, maar zonder rechten |

**Keuzes en bijsturingen tijdens het opbouwen:**
- **Velden:** in het wizardscherm waren eerst alle 11 velden en alle 13 beleidsregels geselecteerd. Teruggebracht tot de 5 nodige velden en 0 beleidsregels.
  - De meegeleverde beleidsregels horen bij andere flows (bv. `default-source-authentication-if-sso`, `default-oobe-*`). Als validatiebeleid zouden ze de registratie laten falen.
- **Het herhalingsveld** is `initial-setup-field-password-repeat`. Die heeft dezelfde sleutel `password_repeat` als het veld van password-change; Authentik werkt op de sleutel, dus het gedrag is gelijk.
- **Een wachtwoordbeleid** (minimale lengte, complexiteit) is nog niet ingesteld → mogelijke verbetering (risicoregister).
- **Gebruikerspad sjabloon:** leeg (het standaardpad). Het heeft geen invloed op de rechten.

## 2026-12-08 – M3, stap 4–6: tests enrollment (IAM-03, IAM-04, IAM-05)

**Uitnodiging:** `kandidaat-test-01`, flow `pp-enrollment`, verloopt na 1 dag, **eenmalig gebruik aan**, geen vaste data. De link (met `itoken`) is als geheim behandeld: niet in chat, screenshots of Git (§10).

| Test | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| IAM-04a: zonder uitnodiging | privévenster → `http://auth.pixelpeak.test/if/flow/pp-enrollment/` | geweigerd | "Aanvraag is geweigerd. Ongeldige uitnodiging/uitnodiging niet gevonden" | PASS |
| IAM-03: geldige uitnodiging | privévenster → de uitnodigingslink, formulier ingevuld (gebruikersnaam `kanidaat01`, naam "Kanidaat Test") | account aangemaakt en ingelogd | ingelogd op `/if/user/#/library`: **"Geen beschikbare toepassingen"** | PASS |
| IAM-03/05: groep | Admin → Directory → Gebruikers → `kanidaat01` → Groepen | alleen `pp-pending-players`, geen superuser | **alleen `pp-pending-players`**, supergebruiker-privileges: **Nee** | PASS |
| eenmalig: uitnodiging verbruikt | Directory → Uitnodigingen | `kandidaat-test-01` verdwenen | verdwenen | PASS |
| IAM-04b: hergebruik | een nieuw privévenster → dezelfde link | geweigerd | geweigerd ("ongeldige uitnodiging") | PASS |
| audit | Gebeurtenissen → Logs, filter `kanidaat01` | creatie, schrijven, login traceerbaar | `Model created` + `Model updated` (Authenticated as Anonymous user), `User was written to`, `Login`, `Logout`, allemaal 2026-12-08 20:27–20:31, client-IP **100.94.52.111** | PASS |

**Waarnemingen:**
- **Client-IP in de audit:** 100.94.52.111 is het Tailscale-adres van de testlaptop, niet 10.20.27.191 (edge01). Authentik neemt het echte client-IP dus over uit `X-Forwarded-For` van Traefik.
  - Gevolg: de standaardinstelling `trusted_proxy_cidrs` vertrouwt héle privéranges. Na M5 + een beperking tot `10.20.27.191/32` kan alleen Traefik dat IP nog aanleveren (zie de open punten bij media01).
- **"Authenticated as Anonymous user"** bij `Model created`: correct. Het account is aangemaakt door een niet-ingelogde bezoeker via de flow, niet door een beheerder.
- **Tikfout in de testgebruikersnaam:** `kanidaat01` in plaats van `kandidaat01`. Bewust zo gelaten: het is een testaccount, en de naam staat zo in de audit.
- **Bevinding: zwak wachtwoord aanvaard.** Voor het testaccount werd een wachtwoord gelijk aan de gebruikersnaam aanvaard, omdat er geen validatiebeleid op `pp-enrollment-prompt` staat.
  - Actie: een wachtwoordbeleid toevoegen (minimale lengte + een sterktecontrole) en hertesten met een zwak wachtwoord (verwacht: geweigerd).
  - Daarna het wachtwoord van het testaccount wijzigen, of het account na de tests verwijderen.

**Nog open voor M3:** de test met een **verlopen** uitnodiging (IAM-04c); goedkeuring (een groep toekennen) en offboarding (deactiveren, sessies) met een audit (IAM-06); de lifecycle-documentatie.

---

## 2026-12-08 – M3, stap 7: wachtwoordbeleid `pp-password-policy` + hertest (en IAM-04c)

**IAM-04c, verlopen uitnodiging:** een uitnodiging met een vervaldatum in het verleden → geweigerd ("ongeldige uitnodiging"). **PASS.**

**Beleid** (Admin → Aanpassing → Beleid → Password Policy), naam `pp-password-policy`:

| Instelling | Waarde | Waarom |
|---|---|---|
| Wachtwoordveld | `password` | dezelfde key als het promptveld |
| Statische regels | aan, minimale lengte **12** | een ondergrens die elke gebruiker begrijpt |
| HaveIBeenPwned | aan, toegestaan aantal **0** | weigert wachtwoorden uit bekende datalekken |
| zxcvbn | aan, drempel **2** | weigert voorspelbare wachtwoorden (bv. gelijk aan de gebruikersnaam), ook als ze lang zijn |
| Foutmelding | "Wachtwoord te zwak: minstens 12 tekens en niet eenvoudig te raden." | duidelijk voor de kandidaat, zonder te verklappen welke controle faalde |

**Koppeling:** `pp-enrollment-prompt` → validatiebeleid = `pp-password-policy`. Het beleid geldt dus bij de inschrijving, vóór het account wordt aangemaakt.

**HIBP en privacy:**
- **k-anonymity:** Authentik stuurt alleen de eerste 5 tekens van de SHA-1-hash naar de API, nooit het wachtwoord zelf. De vergelijking gebeurt lokaal.
- **Afhankelijkheid:** media01 heeft uitgaand internet nodig naar `api.pwnedpasswords.com`. Valt dat weg, dan kan de inschrijving falen. Dit komt in het risicoregister.
- De HIBP-schakelaar kon in de UI niet uitgezet worden. We hebben hem bewust aan gelaten, want het is de sterkere keuze.

**Hertest van de bevinding:**

| Test | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| zwak wachtwoord | uitnodiging `kandidaat-test-02`, formulier met een zwak wachtwoord | geweigerd | "Wachtwoord te zwak: minstens 12 tekens en niet eenvoudig te raden." | PASS |
| sterk wachtwoord | hetzelfde formulier, e-mail `kandidaat02@pixelpeak.test`, een wachtwoordzin van ≥ 12 tekens (niet gedeeld) | account aangemaakt | aangemaakt, ingelogd op "Geen beschikbare toepassingen" (dus de HIBP-API was bereikbaar) | PASS |

**Les:** gebruik voor testaccounts e-mailadressen op `.test`. Dat TLD is gereserveerd (RFC 2606), zodat er nooit een mail bij een echte persoon terechtkomt. `pp.be` kan een echt domein zijn.

**Opgevolgd:** het account `kanidaat01` (met het zwakke wachtwoord van vóór het beleid) is op 2026-12-08 **verwijderd**. `kanidaat-test-02` blijft bestaan als bewijs.

---

## 2026-12-08 – M3, stap 8: goedkeuring `kanidaat-test-02` + audit

**Actie:** Admin → Directory → Gebruikers → `kanidaat-test-02` → Groepen: toegevoegd aan `pp-map-viewers`, verwijderd uit `pp-pending-players`.
**Resultaat:** alleen `pp-map-viewers`, supergebruiker-privileges: Nee. **PASS.**

**Audit** (Gebeurtenissen → Logs, zoeken op de **groepsnaam**, niet op de gebruiker):
- `Model updated`, model `group` `pp-map-viewers`, 2026-12-08 20:52:26, client-IP 100.94.52.111;
- context: `POST /api/v3/core/groups/<id>/add_user/`;
- uitgevoerd door: **`akadmin`**.

**Waarnemingen:**
- Een lidmaatschapswijziging wordt gelogd als een wijziging aan de **groep**. Zoeken op de gebruikersnaam van de kandidaat toont ze dus niet.
- **Beperking van de audit:** het event bevat het pad `add_user`, maar **niet welke gebruiker** werd toegevoegd. De koppeling met `kanidaat-test-02` maak je via het tijdstip en het tabblad Groepen van de gebruiker. Dit noteren we in de lifecycle-documentatie.
- **Bevinding: gedeeld beheerdersaccount.** De actie staat op naam van **`akadmin`**, het bootstrap-account. Hetzelfde account werd op 2026-12-06 door de teammate gebruikt (client-IP 10.21.2.100).
  - Gevolg: de audit kan niet aantonen *welke persoon* een kandidaat goedkeurde. Dat is in strijd met §6.4 (geen gedeelde accounts).
  - Voorgestelde actie: persoonlijke beheerdersaccounts per teamlid; `akadmin` daarna alleen als break-glass-account (een sterk wachtwoord, niet dagelijks gebruikt) of gedeactiveerd.
  - **Beslissing van het team (2026-12-08): we houden het gedeelde `akadmin`-account.** Dit is een bewust aanvaard risico en komt in het risicoregister.
  - Gevolgen:
    - De audit identificeert het account, niet de persoon.
    - Dit wijkt af van §6.4.
  - Compenserende maatregelen:
    - een sterk, uniek wachtwoord;
    - het client-IP in de audit onderscheidt de beheerders (Tibo via Tailscale 100.94.52.111, de teammate 10.21.2.100);
    - wie wat doet, staat ook in deze werklog.

---

## 2026-12-08 – M3, stap 9: offboarding `kanidaat-test-02` (IAM-06)

**Opzet:** de testgebruiker is ingelogd in een privévenster. De beheerder deactiveert het account terwijl die sessie loopt.

| Test | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| lopende sessie | privévenster ingelogd als `kanidaat-test-02` → de beheerder deactiveert → F5 | sessie beëindigd | meteen naar het loginscherm | PASS |
| opnieuw inloggen | inloggen als `kanidaat-test-02` | geweigerd | "ongeldig wachtwoord" | PASS |
| audit | Gebeurtenissen → Logs | deactivering + mislukte login traceerbaar | zie de tijdlijn hieronder | PASS |

**Audittijdlijn** (alles vanaf client-IP 100.94.52.111, op 2026-12-08):

| Tijd | Actie | Gebruiker | Betekenis |
|---|---|---|---|
| 20:49:20 | Model created / User was written to / Login | `kanidaat-test-02` (Anonymous) | registratie via de uitnodiging |
| 20:52:26 | Model updated (group `pp-map-viewers`, `add_user`) | `akadmin` | goedkeuring |
| 20:52:33 | Model updated | `akadmin` | uit `pp-pending-players` gehaald |
| 20:57:08 | Login | `kanidaat-test-02` | testsessie gestart |
| 20:57:46 | Model updated | `akadmin` | deactivering |
| 20:58:03 | **Failed login** | `kanidaat-test-02` | de poging na de deactivering is geweigerd |

**Waarnemingen:**
- **Geen user enumeration:** een gedeactiveerd account krijgt dezelfde melding als een fout wachtwoord. Een aanvaller kan dus niet afleiden welke accounts bestaan of uitgeschakeld zijn.
- **Sessie-intrekking:** Authentik controleert `is_active` bij elke request. Daardoor is de sessie onmiddellijk ongeldig, zonder dat iemand ze handmatig moet verwijderen.
- **Volledige lifecycle aangetoond:** uitnodiging → registratie (pending) → goedkeuring (een groep) → deactivering, allemaal in de audit.

---

## 2026-12-08 – S2: forward auth voor `map.pixelpeak.test` (MAP-01/02)

**Authentik (door Tibo, via de UI):**
- **Applicatie** `Wereldkaart` (slug `pp-map`), provider **`pp-map-provider`**:
  - type Proxy, modus **Forward auth (single application)**;
  - externe host `http://map.pixelpeak.test`;
  - autorisatieflow `default-provider-authorization-implicit-consent`;
  - token geldig `hours=24`.
- **Binding:** groep **`pp-map-viewers`**, volgorde 0, time-out 30, failure result **Don't Pass** (fail closed). Beleidsengine `ANY`.
  - Zonder binding zou elke ingelogde gebruiker binnen geraken, ook iemand in `pp-pending-players`.
- **Embedded outpost:** `Wereldkaart` toegevoegd.
  - **Fout gevonden:** `authentik_host` stond op `http://10.20.27.192:9000`.
    - De browser zou daardoor rechtstreeks naar de backend op media01 gestuurd worden, langs Traefik heen.
    - Na M5 zou die redirect bovendien doodlopen.
  - Aangepast naar **`http://auth.pixelpeak.test`**. De outpostlijst toont "Logging in via http://auth.pixelpeak.test" en "Last seen" in het groen.

**edge01:** een nieuw bestand **`traefik/dynamic/authentik.yml`**:

```yaml
http:
  middlewares:
    authentik:
      forwardAuth:
        address: "http://10.20.27.192:9000/outpost.goauthentik.io/auth/traefik"
        trustForwardHeader: false
        authResponseHeaders:
          - X-authentik-username
          - X-authentik-groups
          - X-authentik-email
          - X-authentik-name
          - X-authentik-uid
  services:
    authentik-outpost:
      loadBalancer:
        servers:
          - url: "http://10.20.27.192:9000"
```

**`traefik/dynamic/map.yml`** (backup in `~/map.yml.bak-auth`, bewust buiten `dynamic/`):
- router `map` krijgt de middlewares `security-headers` + **`authentik`**;
- een extra router **`map-outpost`**: `Host(map.pixelpeak.test) && PathPrefix(/outpost.goauthentik.io/)`, **priority 100**, service `authentik-outpost`. Die vangt de OAuth-callback op.

**Waarom deze keuzes:**
- **`trustForwardHeader: false`:** Traefik zet de `X-Forwarded-*`-headers zelf en neemt die van de client niet over. Zo kan niemand de outpost misleiden over de gevraagde host of URL.
- **`authResponseHeaders`:** alleen deze headers gaan van Authentik naar de backend. Een header met dezelfde naam die de client zelf meestuurt, wordt vervangen. Dat wordt getest bij IAM-02.
- **priority 100:** anders vangt de gewone kaartroute ook de callback op, met een loginlus als gevolg.
- **De backup staat buiten `dynamic/`:** de file provider leest élk bestand in die map, dus daar zou de backup dubbele routers opleveren.

**Tests:**

| Test | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| outpost bereikbaar vanaf edge01 | `curl` met `X-Forwarded-Host: map.pixelpeak.test` naar `:9000/outpost.goauthentik.io/auth/traefik` | 302 naar de login | 302 → `http://auth.pixelpeak.test/application/o/authorize/?client_id=…&response_type=code&…&state=<...>` | PASS |
| MAP-02a: anoniem | laptop `curl.exe http://map.pixelpeak.test/` | 302 naar Authentik (vroeger 200) | 302 → `auth.pixelpeak.test/application/o/authorize/…` | PASS |
| MAP-01: lid van `pp-map-viewers` | privévenster, login `kanidaat-test-02` | de kaart | de kaart zichtbaar | PASS |
| MAP-02b: ingelogd, maar geen lid | alle privévensters gesloten, nieuw privévenster, login `test-media`, F12 → cache uit, Ctrl+Shift+R op `map.pixelpeak.test` | geweigerd | Authentik op `/application/o/authorize/…`: **"Toestemming geweigerd – test-media – Verzoek is geweigerd."** (screenshot) | PASS |

**Valkuil tijdens het testen (browsercache):**
- De eerste poging met `test-media` toonde het **BlueMap-logo** + "Failed to load BlueMap webapp! Make sure you have WebGL2 enabled".
- **Hypothese:** `index.html` kwam uit de **browsercache**, van vóór de forward auth. De datarequests (`settings.json`, tegels) gingen wel naar de server, werden geweigerd, en BlueMap gaf daardoor een generieke foutmelding.
- **Getest:** met "Cache uitschakelen" + een harde herlaadbeurt toont de browser de Authentik-weigering en niet meer het logo. Hypothese bevestigd: **er lekte geen kaartdata**.
- **Les:**
  - Test toegangscontrole altijd met **een uitgeschakelde cache** en **alle privévensters gesloten**. Privévensters delen in Chromium onderling cookies en cache.
  - De foutmelding over WebGL2 is misleidend: BlueMap toont ze bij élke laadfout.

**IAM-02, spoofingtest** (laptop, niet ingelogd):

| Test | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| valse identiteitsheaders | `curl.exe -H "X-authentik-username: akadmin" -H "X-authentik-groups: pp-map-viewers\|authentik Admins" http://map.pixelpeak.test/` | 302 (genegeerd) | **302** | PASS |
| valse forwardheaders | `curl.exe -H "X-Forwarded-Host: auth.pixelpeak.test" -H "X-Forwarded-Uri: /outpost.goauthentik.io/callback" http://map.pixelpeak.test/` | 302 (genegeerd) | **302** | PASS |

**Verklaring:**
- De outpost beslist alleen op basis van zijn **eigen sessiecookie**, nooit op basis van headers die de client meestuurt.
- Door `trustForwardHeader: false` vervangt Traefik de `X-Forwarded-*`-headers door zijn eigen waarden.
- Door `authResponseHeaders` overschrijft Traefik na een geslaagde controle de `X-authentik-*`-headers met de waarden van Authentik.
- Rechtstreeks naar de backend gaan (`10.20.27.193:8083`) lukt niet: dat blokkeert `DOCKER-USER` op game01 (MAP-03). Deze laag kan dus niet omzeild worden.

**FAIL-01, Authentik onbereikbaar → fail closed:**

**Methode:** een tijdelijke nftables-tabel **op edge01**, zodat media01 onaangeroerd blijft (afspraak: niets wijzigen op de VM van de teammate):

```bash
sudo nft add table inet pp-failtest
sudo nft add chain inet pp-failtest out '{ type filter hook output priority 0; }'
sudo nft add chain inet pp-failtest pp_fwd '{ type filter hook forward priority 0; }'
sudo nft add rule inet pp-failtest out ip daddr 10.20.27.192 tcp dport 9000 counter reject with tcp reset
sudo nft add rule inet pp-failtest pp_fwd ip daddr 10.20.27.192 tcp dport 9000 counter reject with tcp reset
# opruimen:
sudo nft delete table inet pp-failtest
```

| Tijd | Stap | Resultaat |
|---|---|---|
| 21:22:42 | blokkade actief | tabel aangemaakt |
| ±21:23 | laptop `curl.exe http://map.pixelpeak.test/` | **500** (geen 200): fail closed → **PASS** |
| 21:23:39 | tabel verwijderd | counters: `out` **35 packets / 2060 bytes**, `pp_fwd` 0 |
| daarna | laptop `curl.exe` opnieuw | **302**: de normale toestand is hersteld zonder herstart → **PASS** |

**Waarnemingen:**
- Alleen de **`out`**-chain telde pakketten. Traefik bereikt Authentik dus via de output-hook van de host en niet via forward: de container gebruikt `network_mode: host`.
- Tijdens de test was ook `auth.pixelpeak.test` zelf onbereikbaar, net als in een echte storing.
- **Gedrag van Traefik:** als de forward-auth-server niet antwoordt, geeft `forwardAuth` een **500** en wordt de request **nooit** naar de backend doorgestuurd. Ook gebruikers met een geldige sessiecookie zien dan niets, want de cookie kan niet gecontroleerd worden. Dat is een bewuste afweging: beschikbaarheid ↓ voor vertrouwelijkheid ↑.
- **Typfout in het eerste commando:** de chain heette eerst `fwd`, maar dat is een gereserveerd woord in nft (de statement `fwd`). Hernoemd naar `pp_fwd`.

---

## 2026-12-08 – Adminapp: nulmeting + controle M5 (DOCKER-USER op media01, door de teammate)

**Backend:** de adminapp van de teammate draait op `http://10.20.27.192:8082/`.

**Vanaf edge01:**
- `200`, 1886 B, `text/html; charset=utf-8`;
- headers: `Server: PixelPeakHeaderLab/1.0 Python/3.13.2`, `Cache-Control: no-store`.
- Het is een "header lab": de app toont welke headers ze ontvangt. Dat is bruikbaar als bewijs voor IAM-01/02.

**M5 controleren vanaf de laptop** (de teammate meldt dat M5 af is):

| Doel | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `10.20.27.192:8082` (adminapp) | False | False | PASS |
| `10.20.27.192:9000` (Authentik) | False | False | PASS |
| `10.20.27.192:8096` (Jellyfin) | False | False | PASS |
| `10.20.27.193:25565` (controle: het labnetwerk is bereikbaar) | True | True | (referentie) |

**Conclusie:**
- De backends op media01 zijn niet meer rechtstreeks bereikbaar vanaf de laptop, maar wel vanaf edge01.
- De controle met 25565 toont dat de laptop het labnetwerk wel bereikt. De `False`-resultaten zijn dus echte blokkades, geen netwerkprobleem.
- Hiermee is het risico "forward auth omzeilen via de backend" afgedekt (PRX-02/WEB-02, uit te voeren door de teammate).
- **Regressietest:** de kaart geeft na M5 nog steeds `302`. edge01 bereikt poort 9000 (de outpost) dus nog: de regel is niet te streng.

---

## 2026-12-08 – S2: `admin.pixelpeak.test` met forward auth + verplichte TOTP (IAM-01)

**Ontwerp: step-up-authenticatie.**
- De gewone login blijft voor iedereen dezelfde (gebruikersnaam + wachtwoord).
- Voor de **adminapp** loopt bovendien een **eigen autorisatieflow** die een TOTP-code eist.
- Spelers krijgen dus geen extra drempel. Beheerders krijgen een tweede factor voor de gevoeligste app.

**Authentik (door Tibo, via de UI):**

| Object | Instelling |
|---|---|
| Flow `pp-admin-authorization` | naam "PixelPeak admin authorization", aanwijzing **Autorisatie**, authenticatie "Require authentication" |
| Stage `pp-admin-totp-validate` (Authenticator-validatie), binding 0 | apparaatklassen **alleen TOTP**; laatste validatiedrempel **`seconds=0`** (altijd vragen); niet geconfigureerd → **gebruiker dwingen te configureren**; configuratiestage `default-authenticator-totp-setup`; ongeldig antwoord → RETRY |
| Applicatie `Adminapp` (slug `pp-admin`) | start-URL `http://admin.pixelpeak.test`, beleidsengine ANY |
| Provider `pp-admin-provider` | Proxy, **forward auth (single application)**, externe host `http://admin.pixelpeak.test`, autorisatieflow **`pp-admin-authorization`**, token **`hours=1`** |
| Binding | groep **`pp-it-admins`**, volgorde 0, time-out 30, failure result Don't Pass |
| Embedded outpost | `Adminapp` toegevoegd (naast `Wereldkaart`) |

**Waarom deze keuzes:**
- **Alleen TOTP:** statische back-upcodes zouden met één gelekte code toegang geven.
- **`seconds=0`:** een recente MFA van elders mag niet volstaan.
- **Configureren in plaats van weigeren:** een nieuwe beheerder sluit zichzelf niet buiten, maar komt ook nooit zonder TOTP binnen.
- **`hours=1`:** een beheerderssessie blijft kort geldig. Daarna volgt een nieuwe autorisatie, en dus een nieuwe TOTP-code.

**edge01, `traefik/dynamic/admin.yml`:**
- hetzelfde patroon als `map.yml`;
- router `admin` (middlewares `security-headers` + `authentik`) → `http://10.20.27.192:8082`, met een health check op `/`;
- router `admin-outpost` (priority 100) → `authentik-outpost`.
- De middleware `authentik` uit `authentik.yml` is hergebruikt. DNS bestond al (`admin` staat in beide views sinds 2026-12-03).
- Geen fouten in `docker logs traefik`.

**Tests:**

| Test | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| anoniem | laptop `curl.exe http://admin.pixelpeak.test/` | 302 naar Authentik | 302 → `/application/o/authorize/?client_id=JtixGo…` (een andere client_id dan de kaart, want elke provider heeft een eigen ID) | PASS |
| IAM-01a: geen admin | privévenster, login `test-media` | geweigerd | **"Toestemming geweigerd"**, zonder TOTP-vraag (de groepsbinding wordt vóór de autorisatieflow gecontroleerd) | PASS |
| IAM-01b: admin, eerste keer | privévenster, login `test-it` | TOTP instellen verplicht | QR-code getoond → code ingegeven → toegang. De QR-code is **niet** gescreenshot (TOTP-geheim, §10) | PASS |
| IAM-01c: admin, tweede keer | nieuw privévenster, login `test-it` | een code gevraagd, geen QR | de vraag naar de 6-cijferige code | PASS |
| IAM-01d: foute code | `000000` | geweigerd, opnieuw proberen | geweigerd, opnieuw proberen mogelijk | PASS |
| IAM-01e: juiste code | de code uit de app | adminapp | de adminapp getoond | PASS |

**Bewijs uit de adminapp (een "header lab" dat de ontvangen headers toont):**

```
Forward auth gaf toegang voor test-it.
X-Authentik-Username   test-it
X-Authentik-Groups     pp-it-admins
X-Authentik-Email      (leeg)
X-Authentik-Name       (leeg)
X-Authentik-Uid        <hash>
X-Forwarded-Host       admin.pixelpeak.test
X-Forwarded-Proto      http
```

**Waarnemingen:**
- De backend krijgt de identiteit **van Traefik/Authentik**, niet van de client. E-mail en naam zijn leeg omdat het testaccount die velden niet ingevuld heeft.
- De app vermeldt zelf de **vertrouwensgrens**: *vertrouw deze headers alleen als clients de backend niet rechtstreeks kunnen bereiken*. Daaraan is voldaan dankzij M5: 8082 is vanaf de laptop `False`, en alleen edge01 kan erbij.
**IAM-05 aangevuld:** de identiteit `test-pending` (alleen `pp-pending-players`). Alle privévensters gesloten, nieuw privévenster.

| Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `http://map.pixelpeak.test/` | geweigerd | "Verzoek is geweigerd" | PASS |
| `http://admin.pixelpeak.test/` | geweigerd | "Verzoek is geweigerd" | PASS |

Nog te doen voor IAM-05: Jellyfin (na S1). Minecraft is niet gekoppeld aan Authentik: daar beslissen de Tailscale-policy en de whitelist. Een pending account heeft geen van beide.

- Het TOTP-geheim van `test-it` staat in de authenticator-app van Tibo. Bij de overdracht of na de tests moet het apparaat verwijderd worden: Admin → Gebruikers → `test-it` → MFA-apparaten.

---

## 2026-12-08 – S1, stap 1: Jellyfin-container → Authentik (een voorwaarde voor OIDC)

**Waarom eerst testen:**
- Bij OIDC wisselt **Jellyfin zelf** (server-naar-server) de autorisatiecode in bij Authentik.
- Het kanaal browser → Authentik werkt al. Het kanaal Jellyfin-container → Authentik is een **ander pad**, en dat moet apart werken.

**Diagnose (op media01, alleen-lezen):**

| Test | Resultaat | Conclusie |
|---|---|---|
| `docker exec jellyfin getent hosts auth.pixelpeak.test` | (leeg) | de naam is onbekend in de container: media01 gebruikt de CoreDNS van edge01 niet |
| `docker exec jellyfin curl http://auth.pixelpeak.test/-/health/live/` | `000` | gevolg van de ontbrekende naam |
| `docker exec jellyfin curl -H 'Host: auth.pixelpeak.test' http://10.20.27.191/-/health/live/` | `200` | het netwerkpad media01 → edge01:80 → Traefik → Authentik werkt. **Alleen de naam ontbreekt** |

**Fix (met akkoord van de teammate, op zijn VM):** `extra_hosts` in `/srv/pixelpeak/jellyfin/compose.yml` (backup `compose.yml.bak-oidc`):

```yaml
    restart: unless-stopped
    extra_hosts:
      - "auth.pixelpeak.test:10.20.27.191"
```

**Waarom deze oplossing:**
- **Minimaal:** ze geldt alleen voor de Jellyfin-container. De DNS van de VM blijft ongewijzigd.
- **Declaratief:** ze staat in de compose, dus in Git, en is reproduceerbaar.
- Het verkeer loopt **via Traefik**. De issuer-URL (`http://auth.pixelpeak.test/...`) is dus dezelfde voor de browser en voor de server. Dat is nodig, want OIDC controleert dat de issuer exact overeenkomt.
- Niet rechtstreeks naar `10.20.27.192:9000`: dan zou de issuer verschillen, en dat ging bovendien tegen het M5-ontwerp in.

**Controle:** `docker compose config --quiet` → OK; `docker compose up -d jellyfin` → de container is herstart.

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `getent hosts auth.pixelpeak.test` | 10.20.27.191 | `10.20.27.191 auth.pixelpeak.test` | PASS |
| `curl http://auth.pixelpeak.test/-/health/live/` (vanuit de container) | 200 | `200` | PASS |

---

## 2026-12-08 – S1, stap 2–3: het SSO-plugin in Jellyfin

**Nulmeting:**
- Jellyfin-image `jellyfin/jellyfin:10.11.3`.
- In `/config/plugins` staat alleen `configurations`. Er was dus geen SSO-plugin.

**Bronkeuze:**
- **Fout onderweg:** een eerst gebruikte manifest-URL van een vermeende fork ("Flowfin") gaf **404** vanuit de container. Die informatie kwam uit onbetrouwbare zoekresultaten.
- Daarna is de **oorspronkelijke bron** zelf gecontroleerd: `https://raw.githubusercontent.com/9p4/jellyfin-plugin-sso/manifest-release/manifest.json`.
  - Het manifest bevat **4.0.0.4** met `targetAbi 10.11.0.0`, dus compatibel met 10.11.3.
  - Versie 3.5.x is alleen voor 10.8/10.9.
- **Les:** een download-URL altijd zelf verifiëren (HTTP-code + inhoud) vóór je ze in een configuratie zet.

**Installatie:**
- Jellyfin → Controlepaneel → Plugins → Repositories → `SSO (9p4)` met de bovenstaande URL.
- Catalogus → **SSO Authentication 4.0.0.4** → installeren → Jellyfin herstart.
- Status **Active**.

**Risico (voor het risicoregister):**
- Het project `9p4/jellyfin-plugin-sso` is **gearchiveerd sinds 2026-05-12**: geen beveiligingsupdates meer.
- Het README noemt het "alpha software".
- Het is code van een derde partij die in het Jellyfin-proces draait.
- **Aanvaard voor de labomgeving.** Maatregelen:
  - een vaste versie;
  - Jellyfin alleen bereikbaar via Traefik (M5);
  - toegang alleen voor `pp-media-users`.
- In productie zou dit een fork met onderhoud of een native OIDC-oplossing vergen.

---

## 2026-12-08 – S1, stap 4–6: OIDC-provider, pluginconfiguratie en het eerste inloggen

**Authentik:**
- Applicatie `Jellyfin` (slug `pp-jellyfin`), start-URL `http://jellyfin.pixelpeak.test/`.
- Provider **`pp-jellyfin-provider`** (OAuth2/OpenID):
  - autorisatieflow `default-provider-authorization-implicit-consent`;
  - clienttype **Vertrouwelijk**;
  - redirect-URI **Strict** `http://jellyfin.pixelpeak.test/sso/OID/redirect/authentik`;
  - ondertekeningssleutel `authentik Self-signed Certificate` (RS256), geen encryptiesleutel;
  - de standaardscopes `openid email profile` (`profile` levert de claim `groups`).
- Binding: groep **`pp-media-users`**.
- **Geen outpost nodig:** Jellyfin praat zelf OIDC met de Authentik-server. Bij forward auth is dat Traefik via de outpost.
- Het client secret wordt **niet** gedocumenteerd (§10).

**Discovery vanuit de Jellyfin-container:**
```
"issuer": "http://auth.pixelpeak.test/application/o/pp-jellyfin/"
"authorization_endpoint": "http://auth.pixelpeak.test/application/o/authorize/"
"token_endpoint": "http://auth.pixelpeak.test/application/o/token/"
```
De issuer komt exact overeen met het endpoint in het plugin. Browser en server gebruiken dezelfde naam via Traefik.

**Pluginconfiguratie (Jellyfin → Plugins → SSO Authentication):**

| Instelling | Waarde | Waarom |
|---|---|---|
| Naam van de provider | `authentik` | moet overeenkomen met `/redirect/authentik` |
| OpenID Endpoint | `http://auth.pixelpeak.test/application/o/pp-jellyfin/` | |
| Enable Authorization by Plugin | aan | rechten volgen uit de groepen |
| Enable All Folders | uit; alleen `PixelPeak Test Media` | least privilege |
| Roles | `pp-media-users` | tweede controle in Jellyfin (defense in depth) |
| Admin Roles | leeg | niemand wordt Jellyfin-admin via SSO |
| Role Claim | `groups` | |
| **Disable OpenID HTTPS Discovery (Insecure)** | **aan** | het lab heeft geen TLS. **Risico:** de token-uitwisseling loopt onversleuteld over het labnetwerk → risicoregister |

**Probleem 1: "Logging in…" bleef hangen.**
- **Jellyfin-logs:** `Processing response` → `Is request linking: False`. De code-uitwisseling met Authentik lukte dus, en client-ID, secret, issuer en redirect klopten.
  - Een latere `invalid_grant` kwam van een herlaadbeurt: een autorisatiecode is eenmalig, dus dat is verwacht.
- **Browserconsole:** `Refused to display 'http://jellyfin.pixelpeak.test/' in a frame because it set 'X-Frame-Options' to 'deny'`.
- **Oorzaak:** de pagina van het plugin laadt Jellyfin in een iframe van **dezelfde site** om de sessie in de webapp te zetten. De centrale middleware `security-headers` (`frameDeny: true`) verbiedt elk iframe.
- **Oplossing:** een eigen middleware **`security-headers-jellyfin`** in `jellyfin.yml`. Die is identiek aan `security-headers`, maar met `customFrameOptionsValue: "SAMEORIGIN"`. Backup: `~/jellyfin.yml.bak-sso`.
  - Andere sites mogen Jellyfin nog steeds niet framen, dus de bescherming tegen clickjacking blijft.
  - De andere routes zijn ongewijzigd.
- **Controle (laptop):**
  - `jellyfin.pixelpeak.test` → `X-Frame-Options: SAMEORIGIN`;
  - `map.pixelpeak.test` → `X-Frame-Options: DENY`.
- **Les:** een security-header kan legitieme functionaliteit breken. Versoepel dan alleen voor die ene route, en alleen zoveel als nodig.

**Hertest:**

| Test | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| JEL-01a: SSO-login | privévenster → `http://jellyfin.pixelpeak.test/sso/OID/start/authentik` → Authentik-login `test-media` | ingelogd in Jellyfin | ingelogd in Jellyfin | PASS |
| JEL-02: geen mediagroep | alle privévensters gesloten, nieuw venster → dezelfde start-URL → login met **`test-map`** (alleen `pp-map-viewers`, geen `pp-media-users`) | geweigerd | Authentik: **"Verzoek is geweigerd"**. Jellyfin wordt niet bereikt en er wordt geen Jellyfin-account aangemaakt | PASS |

| JEL-01b: SSO vanuit de Authentik-bibliotheek + afspelen | ingelogd op `auth.pixelpeak.test` als `test-media` → tegel "Jellyfin" | in Jellyfin zonder tweede login; een testbestand speelt af | eerst **wel een tweede login** (zie hieronder); na de aanpassing: rechtstreeks binnen, het testbestand speelt af | PASS |
| VPN-01: Jellyfin via Tailscale | de laptop thuis (alleen via Tailscale verbonden) → `jellyfin.pixelpeak.test` (de tailnet-view van DNS → 100.79.247.2 → Traefik) | login + afspelen | lukt (JEL-01a/b) | PASS |

| IAM-05: Jellyfin-deel | ingelogd als `test-pending` (alleen `pp-pending-players`). (a) de Authentik-bibliotheek; (b) de URL rechtstreeks ingetypt: `/sso/OID/start/authentik` | (a) geen apps; (b) geweigerd | (a) een leeg dashboard; (b) **"Toestemming geweigerd – test-pending – Verzoek is geweigerd."** | PASS |

**IAM-05, het totaalbeeld voor `test-pending`:**
- Kaart, admin en Jellyfin: geweigerd.
- Minecraft: geen toegang, want het account staat niet in de Tailscale-policy en niet op de whitelist.
- **Les:** een verborgen tegel is geen toegangscontrole. Daarom is ook de directe URL getest.

**Probleem 2: een tweede login vanuit de Authentik-bibliotheek.**
- **Oorzaak:** de start-URL van de applicatie was `http://jellyfin.pixelpeak.test/`, het gewone Jellyfin-loginscherm. Jellyfin vraagt pas bij `/sso/OID/start/authentik` aan Authentik wie je bent.
- **Oplossing:** de start-URL is `http://jellyfin.pixelpeak.test/sso/OID/start/authentik`. Authentik ziet de bestaande sessie en stuurt de browser meteen terug: echte single sign-on.

**Twee inlogwegen naast elkaar:**
- `/sso/OID/start/authentik` → Authentik (groep, wachtwoordbeleid, audit, offboarding).
- Het gewone Jellyfin-loginscherm → een lokaal Jellyfin-wachtwoord.
  - SSO-gebruikers krijgen van het plugin een onbekend, willekeurig wachtwoord en kunnen dus alleen via SSO binnen.
  - Het risico zit in **extra lokale accounts**: elk lokaal account is een weg rond Authentik.

**Controle van de gebruikers in Jellyfin (Controlepaneel → Gebruikers):** alleen **`root`** (lokaal) en **`test-media`** (aangemaakt door SSO).
- Er zijn geen achtergebleven lokale testaccounts.
- Het geweigerde account van JEL-02 heeft ook geen Jellyfin-gebruiker gekregen.

**Rechten van de SSO-gebruiker `test-media` in Jellyfin** (gecontroleerd door Tibo):
- "Deze gebruiker mag de server beheren": **uit**.
- Media afspelen: aan.
- Bibliotheektoegang: alleen **PixelPeak Test Media**.
- Media verwijderen: geen.
- **Opgemerkt:** "Aantal aanmeldpogingen voordat de gebruiker wordt buitengesloten" staat op `-1` (uit).
  - Voor SSO-gebruikers is dat niet relevant: zij loggen niet in met een Jellyfin-wachtwoord.
  - Voor `root` controleren en eventueel op `0` zetten (de standaard: 5 pogingen voor een beheerder), in overleg met de teammate.

**`root` = break-glass-account (een aanvaard risico):**
- Het blijft als noodtoegang wanneer Authentik uitvalt (zie FAIL-01).
- Voorwaarden: één account, een sterk wachtwoord, niet voor dagelijks gebruik, en vermeld in het risicoregister.
- De lokale login volledig uitschakelen zou Jellyfin onbeheerbaar maken bij een storing van Authentik.

**Opmerking over `kanidaat-test-02`:** het account werd voor deze test **opnieuw geactiveerd**. Die heractivering staat ook in de audit, dus het bewijs voor IAM-06 (de deactivering om 20:57:46) blijft behouden.

**Waarneming:** forward auth gebruikt intern een **OAuth2 authorization-code flow**. Na de login keert de browser terug naar `map.pixelpeak.test/outpost.goauthentik.io/callback`. De outpost zet daar een sessiecookie voor `map.pixelpeak.test` en stuurt de browser terug naar de oorspronkelijke URL.

---

## 2026-12-10 – SEC-01: Guest bereikt geen interne of managementzone

**Zonedefinitie Guest:**
- Jullie lab heeft geen apart gast-VLAN.
- **Guest** = een niet-vertrouwd toestel **zonder tailnet-lidmaatschap** en **zonder toegang tot het labnetwerk** (geen schoolnetwerk of NetBird).
- **Enforcement:**
  - Tailscale (alleen geauthenticeerde nodes, **geen subnetrouter**, geen geadverteerde routes);
  - de labadressen 10.20.27.x zijn niet gerouteerd van buiten het schoolnetwerk;
  - de host-firewall (`pp_host`) laat SSH, DNS en HTTP alleen toe vanaf 10.20.0.0/15 of `tailscale0`.

**Uitvoerder:** Tibo.
**Precondities:**
- de beheerderslaptop, thuis;
- `tailscale down` (status "Tailscale is stopped");
- geen labverbinding.

| Doel | Commando | Verwacht | Werkelijk | Status |
|---|---|---|---|---|
| edge01 Traefik (tailnet) | `Test-NetConnection 100.79.247.2 -Port 80` | False | False (ping time-out) | PASS |
| media01 SSH (tailnet) | `Test-NetConnection 100.95.194.38 -Port 22` | False | False | PASS |
| game01 Minecraft (tailnet) | `Test-NetConnection 100.84.147.116 -Port 25565` | False | False | PASS |
| edge01 SSH (lab) | `Test-NetConnection 10.20.27.191 -Port 22` | False | False | PASS |
| media01 Authentik (lab) | `Test-NetConnection 10.20.27.192 -Port 9000` | False | False | PASS |
| interne naam | `Resolve-DnsName jellyfin.pixelpeak.test` | niet opgelost | geen antwoord (zonder tailnet geen Split DNS) | PASS |

**Conclusie:**
- Een toestel buiten het tailnet en buiten het lab bereikt niets: geen web, geen SSH, geen game, geen beheer.
- De Tailscale-adressen (100.x) zijn alleen bereikbaar voor geauthenticeerde nodes.
- Daarna opnieuw verbonden met `tailscale up`.

---

## 2026-12-10 – SEC-02: Staff/playtester bereikt geen beheerinterface

**Zonedefinitie Staff:**
- een tailnetgebruiker of labgebruiker **zonder** `group:it-admins` in Tailscale en **zonder** `pp-it-admins` in Authentik.
- Hier getest met de playtesteridentiteit.

**Beheerinterfaces (zone Management):**
- SSH op de drie VM's;
- het Traefik-dashboard (127.0.0.1:8090, alleen via een SSH-tunnel);
- de adminapp (`admin.`);
- de beheerinterface van Authentik (`/if/admin/`).

**Uitvoerder:** Tibo.
**Precondities:**
- de laptop thuis;
- het Tailscale-profiel `4dcc` (`<playtester>@gmail.com`, toestel `laptop-van-tibo-1`, 100.123.214.111, lid van `group:minecraft`, **niet** van `group:it-admins`);
- in de browser: Authentik-identiteit `test-playtester`.

`tailscale status` als playtester toont alleen `edge01` en `game01`. **`media01` is onzichtbaar**, want er is geen enkele grant naar `tag:media`.

| Doel | Actie | Verwacht | Werkelijk | Enforcement point | Status |
|---|---|---|---|---|---|
| SSH edge01 | `Test-NetConnection 100.79.247.2 -Port 22` | False | False (ping wel OK) | Tailscale-policy (tcp/22 alleen voor `group:it-admins`) | PASS |
| SSH game01 | `Test-NetConnection 100.84.147.116 -Port 22` | False | False (ping wel OK) | Tailscale-policy | PASS |
| SSH media01 | `Test-NetConnection 100.95.194.38 -Port 22` | False | False, **ook geen ping** | Tailscale-policy (de node is onzichtbaar) | PASS |
| Traefik-dashboard | `Test-NetConnection 100.79.247.2 -Port 8090` | False | False | entrypoint alleen op loopback + `pp_host` | PASS |
| **controle:** Traefik web | `Test-NetConnection 100.79.247.2 -Port 80` | True | **True** | `autogroup:member` → `tag:edge:80` | PASS (positieve referentie) |
| adminapp | browser `http://admin.pixelpeak.test/` als `test-playtester` | geweigerd | **"Toestemming geweigerd"** | Authentik-binding `pp-it-admins` | PASS |
| Authentik-beheer | browser `http://auth.pixelpeak.test/if/admin/` als `test-playtester` | geen beheer | doorgestuurd naar de gebruikersinterface | Authentik (geen superuser) | PASS |

**Conclusie:**
- De playtester bereikt het webtoegangspunt (dat is bedoeld), maar geen enkele beheerinterface, op netwerkniveau noch op applicatieniveau.
- De ping naar edge01/game01 slaagt, maar de SSH-poort niet. Dat bewijst dat de Tailscale-policy **per poort** filtert, niet per toestel.

---

## 2026-12-10 – VPN-04: gelaagde toegang (playtester)

**Uitvoerder:** Tibo. **Precondities:** de laptop thuis, de identiteiten hieronder per laag.

| Laag | Identiteit | Actie | Verwacht | Werkelijk | Enforcement point | Status |
|---|---|---|---|---|---|---|
| 1. netwerk → proxy | Tailscale-profiel `4dcc` (playtester) | `Test-NetConnection 100.79.247.2 -Port 80` | True | True | Tailscale `autogroup:member` → `tag:edge:80` | PASS |
| 2. applicatie | playtester + Authentik `test-playtester` (`pp-playtesters`, niet `pp-media-users`) | privévenster → `http://jellyfin.pixelpeak.test/sso/OID/start/authentik` | geweigerd | **"Toestemming geweigerd – test-playtester – Verzoek is geweigerd."** | Authentik-binding `pp-media-users` | PASS |
| 3a. SSH, netwerk | playtester | `Test-NetConnection 100.79.247.2 -Port 22` | False | False (zie SEC-02) | Tailscale-policy | PASS |
| 3b. SSH, het account zelf | het beheerderprofiel `aa03` (Tailscale laat tcp/22 toe) | `ssh bestaatniet@100.79.247.2` + willekeurige wachtwoorden | geweigerd | `Permission denied, please try again.` → `Received disconnect … Too many authentication failures` | sshd: `AllowUsers student`, `MaxAuthTries` | PASS |

**Conclusie:**
- Elke laag weigert op zich.
- Zelfs met netwerktoegang (de beheerder) laat sshd geen onbekend account toe. Na een paar pogingen verbreekt sshd de verbinding.
- Bewijs dat lidmaatschap van `pp-playtesters` alleen **geen** Jellyfin-toegang geeft (§6.6).

**Opmerking over het woord "sleutel" in de testomschrijving:**
- SSH gebruikt in dit project bewust **wachtwoordauthenticatie**, zodat de docent kan inloggen (teambeslissing van 2026-12-02).
- Compenserende maatregelen: `AllowUsers`, `MaxAuthTries`, `LoginGraceTime 30`, geen root-login, en alleen bereikbaar via het lab of `group:it-admins`.
- Dit wordt vermeld in het risicoregister.

---

## 2026-12-10 – FAIL-01 aangevuld: alle beschermde routes + de uitnodigingspagina

**Waarom:** FAIL-01 vraagt naast de kaart (getest op 2026-12-08) ook dat:
- een **nieuwe Jellyfin-login** veilig faalt;
- de **adminapp** veilig faalt;
- de **publieke uitnodigingspagina** bereikbaar blijft.

**Uitvoerder:** Tibo.
**Methode:** dezelfde tijdelijke nft-tabel `pp-failtest` op edge01 (output-hook, `ip daddr 10.20.27.192 tcp dport 9000 reject`). media01 blijft onaangeroerd.
**Identiteit:** anoniem (curl vanaf de laptop, beheerderprofiel).

| Route | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `http://map.pixelpeak.test/` | geen toegang (5xx) | **500** | PASS |
| `http://admin.pixelpeak.test/` | geen toegang (5xx) | **500** | PASS |
| `http://auth.pixelpeak.test/` | onbereikbaar | **503** (geen gezonde backend) | PASS |
| `http://join.pixelpeak.test/` | **blijft bereikbaar** | **200** | PASS |
| `http://jellyfin.pixelpeak.test/sso/OID/start/authentik` | geen nieuwe SSO-login | **500** | PASS |

**Opruimen:** om 19:20:13 de counters bekeken (`out`: 6 packets / 444 bytes) en `sudo nft delete table inet pp-failtest` uitgevoerd.

**Conclusie:**
- Bij uitval van de IdP faalt **elke beschermde route gesloten**.
- De statische uitnodigingspagina (`join.`), die geen identiteit nodig heeft, blijft beschikbaar.
- Bestaande Jellyfin-sessies blijven werken, want Jellyfin heeft dan al een eigen sessietoken. Alleen **nieuwe** logins zijn onmogelijk. Dat is een bewuste afweging, en ze staat in het risicoregister.

---

## 2026-12-10 – Storing: Authentik "niet ready" na het roteren van het DB-wachtwoord (troubleshooting)

**Context:** de teammate roteerde de secrets die in de chat gedeeld waren (§10). Tegelijk liep FAIL-01 op edge01.

**Symptoom:** na het verwijderen van de testtabel `pp-failtest` bleven `map.` en `auth.` vanaf de laptop **503** geven (verwacht: 302).

**Afbakening, laag per laag:**

| Stap | Waar | Commando / bron | Resultaat | Conclusie |
|---|---|---|---|---|
| 1 | edge01 | `nft list tables` | `pp-failtest` is weg | onze testblokkade is niet de oorzaak |
| 2 | edge01 | `curl http://10.20.27.192:9000/-/health/live/` | 200 | netwerk OK, het proces van Authentik leeft |
| 3 | edge01 | `curl …/outpost.goauthentik.io/auth/traefik` (rechtstreeks) | **503** | het probleem zit niet in Traefik maar in Authentik zelf |
| 4 | edge01 | `curl -H 'Host: join.pixelpeak.test' http://10.20.27.191/` | 200 | Traefik zelf werkt |
| 5 | edge01 | `docker logs traefik` | 18:16:41Z `context deadline exceeded` (vóór de test); 18:19–18:20Z `connection refused` (de testblokkade) | de traagheid begon al vóór FAIL-01 |
| 6 | edge01 | `curl …/-/health/ready/` | **503** | Authentik is "live" maar niet "ready": typisch voor een DB- of Redis-probleem |
| 7 | media01 | `docker ps` + `docker logs authentik-server` | `FATAL: password authentication failed for user "authentik"`, de gunicorn-worker herstart steeds | **oorzaak gevonden** |

**Oorzaak:**
- Het nieuwe PG-wachtwoord stond al in `/srv/pixelpeak/authentik/.env`, maar **PostgreSQL had nog het oude**.
- `POSTGRES_PASSWORD` in de compose wordt alleen gebruikt bij de **eerste initialisatie** van een leeg datavolume. Een herstart of herbouw van de container wijzigt het wachtwoord in een bestaande database niet.

**Oplossing (door de teammate):**
- het wachtwoord in de DB gelijkgezet met `.env`: `docker exec -it pixelpeak-authentik-postgresql-1 psql -U authentik -d authentik` → `\password authentik`. Interactief, zodat het wachtwoord niet in de shellgeschiedenis of de proceslijst komt;
- Authentik herstart.

**Verificatie (laptop):** `map.pixelpeak.test` → **302**, `auth.pixelpeak.test` → **302**.

**Lessen:**
- **Volgorde bij het roteren van een DB-wachtwoord:** (1) `ALTER USER`/`\password` in de DB → (2) `.env` aanpassen → (3) de applicatie herstarten → (4) `ready` controleren.
- **`live` ≠ `ready`:** een health check op "live" kan groen zijn terwijl de dienst onbruikbaar is. Daarom faalden de beveiligde routes, terwijl Traefik alleen op `/-/health/live/` controleert.
  - Verbeterpunt: de health check van de route `auth` naar `/-/health/ready/` zetten.
- **Gelijktijdig werken op een gedeelde omgeving** maakt de diagnose moeilijker. Daarom: wijzigingen aankondigen, en tijdens een test niet op dezelfde componenten werken.
- **Fail closed in de praktijk:** tijdens de storing gaf geen enkele beschermde route toegang. Ook dit was dus onbedoeld een geslaagde FAIL-01.

---

## 2026-12-10 – IAM-06 aangevuld: offboarding en heronboarding van de VPN- en whitelistrechten (Minecraft)

**Waarom:** IAM-06 vraagt dat goedkeuring en offboarding *alleen de bedoelde groeps-, VPN- en whitelistrechten* wijzigen. Het groepsdeel in Authentik is op 2026-12-08 aangetoond. Dit is het deel voor Minecraft.

**Uitvoerder:** Tibo.
**Identiteit:** het Tailscale-profiel `4dcc` (`<playtester>@gmail.com`, toestel `laptop-van-tibo-1`) + de Minecraft-speler `<speler>`.
**Precondities:** de laptop thuis; de playtester zit in `group:minecraft` en staat op de whitelist.

**Nulmeting:** 25565 → **True**, 80 → **True**.

**Offboarding:**
1. **Het VPN-recht.** Tailscale JSON-editor, in **één** save:
   - `"group:minecraft": []`;
   - in de policytest van de playtester: `tag:game:25565` van `accept` naar `deny`.
   - **Waarom één save:** Tailscale voert de `tests` uit bij elke save. Groep en test apart aanpassen faalt in beide volgordes.
   - **Fout onderweg:** eerst stond er `[""]` (een lege tekst als lid) in plaats van `[]` (een lege lijst). Verbeterd vóór het opslaan.
2. **Het spelrecht.** game01:
   - backup `~/game01.env.bak-iam06`;
   - `MC_WHITELIST=` leeggemaakt in `.env`;
   - `docker compose up -d`.

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `Test-NetConnection 100.84.147.116 -Port 25565` (playtester) | False | eerste poging nog **True**, na de propagatie **False** (ook geen ping) | PASS |
| `tailscale status` (playtester) | game01 onzichtbaar | alleen het eigen toestel + edge01 | PASS |
| `Test-NetConnection 100.79.247.2 -Port 80` (playtester) | **True** (ander recht blijft) | True | PASS |
| `docker exec minecraft cat /data/whitelist.json` | `[]` | `[]` | PASS |
| `docker compose up -d` | alleen minecraft herstart | `map-web Running`, `minecraft Started` | PASS |

**Heronboarding (nodig voor MC-01/VPN-02 tijdens de demo):**
- `.env` teruggezet uit de backup (`chmod 600`), `docker compose up -d`;
- de policy hersteld: de groep met de playtester, de test opnieuw `accept tag:game:25565`.

| Test | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `tailscale status` (playtester) | game01 opnieuw zichtbaar | edge01 + game01 | PASS |
| `Test-NetConnection 100.84.147.116 -Port 25565` (playtester) | True | True | PASS |

**Waarnemingen:**
- **Propagatievertraging:** een wijziging in de Tailscale-policy bereikt de toestellen pas na enkele seconden. Bij offboarding is er dus een kort venster waarin de oude rechten nog gelden.
- **Defense in depth:** het VPN-recht en het spelrecht zijn onafhankelijk. Zonder whitelist komt een speler die via een andere weg (lab) poort 25565 bereikt, de wereld ook niet in.
- **Alleen de bedoelde rechten:** web/DNS (`autogroup:member`) en de kaartdienst op game01 bleven onaangeroerd.

---

## 2026-12-10 – PVE-01: resourcegebruik binnen het budget

**Uitvoerder:** Tibo.
**Commando (op elke VM):**
```bash
echo "== $(hostname) $(date '+%F %T') =="; nproc; uptime; free -m | head -2; df -h / | tail -1; sudo docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}'
```

**Precondities:**
- media01: Jellyfin speelde een testvideo af (`test-media`);
- game01: de Minecraft-server actief;
- edge01: het streamingverkeer liep via Traefik.

**Budget (§5.1) vs. gebruik:**

| VM | vCPU (budget) | Load 1/5/15 min | RAM gebruikt / totaal | RAM beschikbaar | Disk gebruikt / totaal | Status |
|---|---:|---|---|---:|---|---|
| edge01 (20:05) | 1 (1) | 0,11 / 0,04 / 0,01 | 394 / 1469 MiB (27 %) | 1075 MiB | 2,1 / 9,2 GB (24 %) | PASS |
| media01 (20:04) | 2 (2) | 0,35 / 0,35 / 0,42 | 1965 / 5427 MiB (36 %) | 3461 MiB | 6,3 / 28 GB (24 %) | PASS |
| game01 (20:14) | 2 (2) | 1,13 / 0,50 / 0,28 | 1997 / 3417 MiB (58 %) | 1420 MiB | 3,6 / 12 GB (33 %) | PASS |
| **Totaal** | **5 (5)** | | **± 4,3 / 10,1 GiB** | | **12 / 49 GB** | **PASS** |

**Containers (CPU, geheugen / limiet):**
- **edge01:** traefik 0,27 %, **170 / 256 MiB (66 %)**; dns 0,06 %, 22 / 64 MiB.
- **media01:**
  - authentik-server 2,4 %, 541 MiB / 1,5 GiB;
  - authentik-worker 0,4 %, 517 MiB / 1,5 GiB;
  - **jellyfin 1,44 %** (tijdens het afspelen), 416 MiB / 1 GiB;
  - postgresql 69 MiB / 1 GiB;
  - redis 18 / 256 MiB;
  - adminapp 26 / 128 MiB;
  - join-page 10 / 128 MiB.
- **game01:** minecraft 27,8 %, 1,51 / 2,5 GiB; map-web 11 / 256 MiB.

**Conclusie:**
- De drie VM's blijven samen ruim binnen het budget: 5 vCPU, 10,5 GiB RAM en 50 GB disk.
- Elke container heeft een geheugenlimiet en blijft eronder. De limieten van §6 zijn gerespecteerd: Minecraft ≤ 2,5 GB en map-web ≤ 256 MB.

**Waarnemingen:**
- **Direct play:** Jellyfin gebruikt tijdens het afspelen maar 1,44 % CPU. Er wordt dus **niet getranscodeerd**: het bestand gaat ongewijzigd naar de client. Transcoderen zou de 2 vCPU's van media01 bijna volledig belasten.
- **Aandachtspunt Traefik:** 66 % van de geheugenlimiet tijdens het streamen. Bij een OOM-kill vallen **alle** webroutes weg.
  - Dit komt in het risicoregister.
  - Mogelijke maatregel: de limiet verhogen naar 384 MiB. Er is ruimte, want edge01 heeft 1075 MiB beschikbaar.
- **game01** heeft het hoogste relatieve RAM-gebruik (58 %), vooral door de JVM van Minecraft. De load is kortstondig 1,13 op 2 vCPU's, dus nog marge.

**Uit te breiden zodra de diensten komen:** `edge01` TCP 80 + 53 (Traefik, DNS); `media01` webbackends alleen vanaf .191; `game01` TCP 25565 open, kaartpoort alleen vanaf .191; alle VM's Tailscale (UDP 41641); Docker-poorten via `DOCKER-USER`.

---

**Openstaande taken:**

- [x] root-login via SSH uitgeschakeld op alle VM's (wachtwoord-SSH blijft aan, zie beslissing)
- [x] host-firewall (basis) op alle drie de VM's (2026-12-02)
- [x] Docker + Compose geïnstalleerd op de drie VM's (2026-12-02)
- [ ] GitHub-repo aanmaken (de student doet dit zelf, online)
