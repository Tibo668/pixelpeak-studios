# Installatie-runbook – de omgeving reproduceerbaar opbouwen

> **Doel:** iemand met toegang tot een lege Proxmox-node van de groep kan met dit runbook de volledige omgeving opnieuw opbouwen, in dezelfde volgorde als wij.
> **Secrets:** nooit in dit document. Waar een geheim nodig is, staat `<…>`. Echte waarden staan alleen in lokale `.env`-bestanden (chmod 600, niet in Git).
> **Na elke stap:** de controle uitvoeren. Pas als die slaagt, ga je naar de volgende laag.

```mermaid
flowchart TD
    subgraph F1["Fase 1 · fundament"]
        direction LR
        A["0 Proxmox<br/>verkennen"] --> B["1 basis-VM<br/>+ klonen"] --> C["2 SSH +<br/>nftables"] --> D["3 Docker"]
    end
    subgraph F2["Fase 2 · netwerk + eerste dienst"]
        direction LR
        E["4 Tailscale<br/>+ policy"] --> F["5 Minecraft"] --> G["6 DNS +<br/>Split DNS"] --> H["7 Traefik"]
    end
    subgraph F3["Fase 3 · diensten + afscherming"]
        direction LR
        I["8 media01: Jellyfin,<br/>join, Authentik"] --> J["9 DOCKER-USER"] --> K["10 wereldkaart"]
    end
    subgraph F4["Fase 4 · identiteit + bewijs"]
        direction LR
        L["11 enrollment, forward auth,<br/>TOTP, OIDC"] --> M["12 tests"]
    end
    F1 --> F2 --> F3 --> F4
```

---

## 0. Proxmox verkennen (niets wijzigen)

- Summary, Network, opslag bekijken. Noteer de cores, het RAM, de vrije opslag, `vmbr0` en de gateway.
- **Niet wijzigen:** de managementinterface/uplink van de Proxmox-VM (§4.1).
- De ISO rechtstreeks op Proxmox laden: *local → ISO Images → Download from URL* → `debian-13.x-amd64-netinst.iso` van `cdimage.debian.org`.

**Controle:** het IP-blok is vrij (ping .190–.199), en er is ≥ 15 GB opslag over na het plan.

---

## 1. Basis-VM en klonen (ADR-001)

1. VM `9000 debian-base` aanmaken:
   - 1 core, 1536 MiB, **ballooning uit**;
   - 10 GiB op `local-zfs` (VirtIO SCSI single, discard, iothread);
   - een VirtIO-NIC op `vmbr0`, QEMU agent aan.
2. Debian installeren:
   - en_US.UTF-8, Belgisch toetsenbord;
   - een statisch IP `10.20.27.194/16`, gateway en DNS `10.20.0.1`;
   - **het root-wachtwoord leeg** (root vergrendeld, de eerste gebruiker krijgt sudo), gebruiker `student`;
   - alleen *SSH server* + *standard system utilities*.
3. Afwerken:
   ```bash
   sudo apt update && sudo apt full-upgrade -y
   sudo apt install -y qemu-guest-agent curl ca-certificates
   ```
4. `sudo poweroff` → 3 × **Full Clone**:
   - 101 `edge01`: 1 vCPU, 1536 MiB, 10 GiB;
   - 102 `media01`: **2 vCPU**, 5632 MiB, 28 GiB;
   - 103 `game01`: **2 vCPU**, 3584 MiB, 12 GiB.
5. **Eén kloon tegelijk** starten en personaliseren (voorbeeld edge01):
   ```bash
   sudo sed -i 's/10.20.27.194/10.20.27.191/' /etc/network/interfaces
   sudo hostnamectl set-hostname edge01
   sudo sed -i 's/debian-base/edge01/g' /etc/hosts
   sudo rm /etc/machine-id && sudo systemd-machine-id-setup
   sudo rm /etc/ssh/ssh_host_* && sudo dpkg-reconfigure openssh-server
   sudo reboot
   ```
6. **media01/game01: schijf vergroten** (de swap-partitie staat achter `sda1`):
   ```bash
   sudo apt install -y parted cloud-guest-utils
   sudo swapoff -a
   sudo parted -s /dev/sda rm 5 && sudo parted -s /dev/sda rm 2
   sudo sed -i '/swap/d' /etc/fstab
   sudo rm -f /etc/initramfs-tools/conf.d/resume && sudo update-initramfs -u
   sudo growpart /dev/sda 1 && sudo resize2fs /dev/sda1
   ```
7. De basis-VM 9000 verwijderen.

**Controles:**
- in elke VM: `hostname`, `ip -br a` (/16), `ping 10.20.0.1`;
- **`nproc`** (2 op media01/game01!), `free -h`, `df -h /`, `timedatectl` (synchronized);
- `sudo passwd -S root` → `L`;
- `sudo ss -tulpn` → alleen 22 (de listenerinventaris *vóór*).

---

## 2. SSH-hardening + host-firewall (ADR-002)

**SSH** (`/etc/ssh/sshd_config.d/10-pixelpeak.conf`, alle VM's):

```
PermitRootLogin no
PasswordAuthentication yes
MaxAuthTries 3
LoginGraceTime 30
AllowUsers student
```

Toepassen: `sudo sshd -t && sudo systemctl reload ssh`. Test in een **tweede** venster, met de eerste sessie open als vangnet.

**nftables** (`/etc/nftables.conf`), het basisskelet:

```nft
#!/usr/sbin/nft -f
table inet pp_host
delete table inet pp_host
table inet pp_host {
  chain input {
    type filter hook input priority filter; policy drop;
    ct state established,related accept
    ct state invalid drop
    iif "lo" accept
    meta l4proto { icmp, ipv6-icmp } accept
    udp dport 41641 accept                                   # Tailscale direct
    tcp dport 22 ip saddr { 10.20.0.0/16, 10.21.0.0/16 } accept
    iifname "tailscale0" tcp dport 22 accept
    # edge01 extra:
    # tcp dport 80 ip saddr { 10.20.0.0/16, 10.21.0.0/16 } accept
    # iifname "tailscale0" tcp dport 80 accept
    # meta l4proto { tcp, udp } th dport 53 ip saddr { 10.20.0.0/16, 10.21.0.0/16 } accept
    # iifname "tailscale0" meta l4proto { tcp, udp } th dport 53 accept
    meta pkttype { broadcast, multicast } drop                # ruis niet loggen
    limit rate 5/minute log prefix "pp-drop "
  }
}
```

**Drop-in** (vóór Docker, anders wist een restart de Docker-regels):

```bash
sudo mkdir -p /etc/systemd/system/nftables.service.d
printf '[Service]\nExecStop=\nExecStop=/usr/sbin/nft delete table inet pp_host\n' | \
  sudo tee /etc/systemd/system/nftables.service.d/override.conf
sudo systemctl daemon-reload
sudo nft -c -f /etc/nftables.conf && sudo systemctl enable --now nftables
```

**Controles:**
- `ssh student@<ip>` lukt; `ssh root@<ip>` → `not listed in AllowUsers` (`journalctl -u ssh`);
- `sudo sshd -T | grep -E 'permitrootlogin|maxauthtries|allowusers'`;
- een testpoort (bv. TCP/8000) vanaf de laptop → False + een `pp-drop`-regel in `journalctl -k`;
- na een reboot: `sudo nft list table inet pp_host` is identiek.

---

## 3. Docker Engine + Compose (officiële repository)

```bash
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<'EOF'
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: trixie
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

`student` komt **niet** in de groep `docker` (dat staat gelijk aan root). Gebruik altijd `sudo docker …`.

**Controles:**
- `docker --version` (29.x) en `docker compose version` (v2-plugin);
- `sudo systemctl restart nftables && sudo nft list tables` → de Docker-tabellen blijven;
- `sudo docker run --rm busybox:1.37 ping -c 3 deb.debian.org` (NAT werkt).

---

## 4. Tailscale + policy (ADR-003)

1. **Tailnet + policy eerst** (console, JSON editor). Vervang de standaard `* → *` volledig door de policy uit [tailscale-policy.md](../access/tailscale-policy.md) §2, met de `tests`. Een save lukt alleen als alle tests slagen.
2. Op elke VM:
   ```bash
   curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
   curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list | sudo tee /etc/apt/sources.list.d/tailscale.list
   sudo apt update && sudo apt install -y tailscale
   sudo tailscale up --hostname=<vm> --advertise-tags=tag:<edge|media|game> --accept-dns=false
   ```
   De loginlink goedkeuren met een beheerdersaccount. **Bewaar de link niet** (§10).
3. Clients: Tailscale installeren, met een eigen account. De playtester wordt **uitgenodigd** (anders ontstaat er een apart tailnet). Een tweede profiel: `tailscale login` in een **privévenster**, en het juiste tailnet kiezen.

**Controles:**
- `tailscale ip -4`, en `tailscale status --json | grep -A2 Tags`;
- de servers zien elkaar **niet**;
- de beheerder: `ssh student@<100.x>` → `$SSH_CONNECTION` toont de 100.x-bron.

---

## 5. game01: Minecraft (ADR-009)

`~/pixelpeak/game01/compose.yml` (kern, zie de repo [`game01/`](../../game01/)):

```yaml
services:
  minecraft:
    image: itzg/minecraft-server:2026.11.1-java25
    container_name: minecraft
    restart: unless-stopped
    ports: ["25565:25565"]
    environment:
      EULA: "TRUE"
      TYPE: VANILLA
      VERSION: "26.3"
      MAX_PLAYERS: "5"
      MEMORY: "2G"
      VIEW_DISTANCE: "6"
      SIMULATION_DISTANCE: "4"
      ONLINE_MODE: "TRUE"
      ENABLE_WHITELIST: "TRUE"
      ENFORCE_WHITELIST: "TRUE"
      WHITELIST: "${MC_WHITELIST}"           # uit .env, niet in Git
      EXISTING_WHITELIST_FILE: "SYNCHRONIZE"
      ENABLE_RCON: "FALSE"                   # het image zet RCON standaard AAN
    volumes: ["mc-data:/data"]
    mem_limit: 2560m
    cpus: 1.5
    stop_grace_period: 60s
volumes:
  mc-data:
```

```bash
cd ~/pixelpeak/game01
printf 'MC_WHITELIST=<speler>\n' > .env && chmod 600 .env
sudo docker compose config --quiet && sudo docker compose up -d
```

**Controles:**
- `docker compose ps` → healthy;
- `docker exec minecraft grep -E 'rcon|online-mode|white-list' /data/server.properties`;
- `ss -tlnp | grep -E ':(25565|25575)\b'` → alleen 25565;
- `cat /data/whitelist.json` → de speler met een UUID;
- `down` + `up -d` → de wereld blijft.

---

## 6. edge01: DNS

- `~/pixelpeak/edge01/dns/`: een `Corefile` met twee server-blokken (`bind 10.20.27.191` / `bind 100.79.247.2`), elk met `file db.pixelpeak.test.<lab|tailnet> pixelpeak.test`.
- De zonebestanden: een SOA + NS, en de A-records uit het [ip-plan](../network/ip-plan.md) §5.
- Compose-service `dns`: `coredns/coredns:1.15.0`, `network_mode: host`, `read_only`, `cap_drop: [ALL]`, `cap_add: [NET_BIND_SERVICE]`, `mem_limit: 64m`, `cpus: 0.25`, mount `./dns:/etc/coredns:ro`.
- In `pp_host` de 53-regels activeren (zie stap 2).
- Tailscale-console → DNS → Custom nameserver `100.79.247.2`, *Restrict to domain* `pixelpeak.test`.
- `/etc/sysctl.d/90-pixelpeak-nonlocal-bind.conf`: `net.ipv4.ip_nonlocal_bind = 1` → `sudo sysctl -p /etc/sysctl.d/90-pixelpeak-nonlocal-bind.conf`.

**Controles (laptop):**
- `Resolve-DnsName jellyfin.pixelpeak.test -Server 10.20.27.191` → .191;
- `-Server 100.79.247.2` → 100.79.247.2;
- `bestaatniet` → NXDOMAIN;
- `google.com -Server 10.20.27.191` → REFUSED;
- zonder `-Server` (Split DNS): `minecraft.pixelpeak.test` → 100.84.147.116.

---

## 7. edge01: Traefik (ADR-004, ADR-005)

- `traefik/traefik.yml` (statisch) en `traefik/dynamic/*.yml`: zie [reverse-proxy.md](../access/reverse-proxy.md) en de repo [`edge01/traefik/`](../../edge01/traefik/).
- Compose-service `traefik`:
  - `traefik:v3.8.0`, `network_mode: host`;
  - mounts `./traefik/traefik.yml:/etc/traefik/traefik.yml:ro`, `./traefik/dynamic:/etc/traefik/dynamic:ro`;
  - `read_only`, `cap_drop: [ALL]`, `cap_add: [NET_BIND_SERVICE]`, `no-new-privileges`;
  - `mem_limit: 256m`, `cpus: 0.5`, healthcheck `traefik healthcheck --ping`.
- In `pp_host` de 80-regels activeren.

**Controles:**
- `sudo ss -tlnp | grep traefik` → alleen .191:80, 100.79.247.2:80, 127.0.0.1:8090;
- `curl -sI -H 'Host: bestaatniet.pixelpeak.test' http://10.20.27.191/` → 404;
- het dashboard via `ssh -L 8090:127.0.0.1:8090 student@10.20.27.191`.

---

## 8. media01: Jellyfin, uitnodigingspagina, Authentik (teammate)

Pad op de VM: `/srv/pixelpeak/{jellyfin,join-page,authentik}/`. Zie de repo [`media01/`](../../media01/).

| Dienst | Kernpunten |
|---|---|
| Jellyfin | `jellyfin/jellyfin:10.11.3`; volumes `/config` + `/cache`; media **read-only** (`./media:/media:ro`, ≤ 1 GB legale testmedia); `ports: "10.20.27.192:8096:8096"`; `extra_hosts: "auth.pixelpeak.test:10.20.27.191"`; geen `devices:` (geen HW-acceleratie); een geheugenlimiet. De eerste configuratie via een **SSH-tunnel**, met een lokaal break-glass-account `root` |
| uitnodigingspagina | nginx, vastgepind op een **digest** (`nginx@sha256:…`), de site read-only; `ports: "10.20.27.192:8081:80"`; de healthcheck op `:80` |
| Authentik | `ghcr.io/goauthentik/server:2025.10.0` (server + worker, **dezelfde** versie), `postgres:17-alpine`, `redis:7-alpine`. Netwerken: `authentik-db` (**internal**: postgres + server + worker), `authentik-app`, `authentik-outpost`. **Geen** `ports:` op postgres/redis. `ports: "10.20.27.192:9000:9000"`. `.env` met `PG_PASS`, `AUTHENTIK_SECRET_KEY` (`openssl rand -base64 60`), **chmod 600** |
| adminapp | een kleine Python-app (header lab) op `10.20.27.192:8082` |

**De Authentik initial setup** doe je **meteen** via een tunnel (`ssh -L 9000:10.20.27.192:9000 …` → `/if/flow/initial-setup/`). Tot dan kan iedereen die de pagina bereikt de admin aanmaken.

**Traefik-routes** (op edge01): `join.yml`, `jellyfin.yml` (middleware `security-headers-jellyfin`), `auth.yml`.

**Controles:**
- `sudo ss -tlnp` op media01: geen 5432 of 6379;
- `docker network inspect`: postgres zit alleen in het internal-netwerk;
- vanaf edge01: `curl -sI http://10.20.27.192:8096/health` → 200, en `…:8081/` → 200;
- via Traefik: `join` 200, `auth` 302.

### 8.1 Een DB-wachtwoord roteren (les uit incident B)

```text
1. docker exec -it <postgres-container> psql -U authentik -d authentik   →  \password authentik
2. het nieuwe wachtwoord in /srv/pixelpeak/authentik/.env zetten (chmod 600)
3. sudo docker compose up -d   (server + worker)
4. curl http://10.20.27.192:9000/-/health/ready/   → 200 (niet alleen /live/)
```

`POSTGRES_PASSWORD` wordt alleen gebruikt bij de **eerste** initialisatie van een leeg volume.

---

## 9. `DOCKER-USER`: backends alleen vanaf edge01

**game01** (script in de repo: [`scripts/game01/pp-docker-user.sh`](../../scripts/game01/pp-docker-user.sh) + [unit](../../scripts/game01/pp-docker-user.service)):

```bash
sudo install -m 750 pp-docker-user.sh /usr/local/sbin/pp-docker-user.sh
sudo install -m 644 pp-docker-user.service /etc/systemd/system/pp-docker-user.service
sudo systemctl daemon-reload && sudo systemctl enable --now pp-docker-user
```

**media01** (M5, teammate): hetzelfde principe voor 8096, 8081, 8082 en 9000. Poort 9443 is niet gepubliceerd. Match op `--ctorigdstport`, en alleen bron `10.20.27.191`. Persistent via een systemd-unit na `docker.service`.

**Controles:**
- laptop → de backendpoorten: False;
- laptop → `10.20.27.193:25565`: True (referentie);
- edge01 → de backends: 200;
- na een reboot opnieuw.

---

## 10. game01: wereldkaart (ADR-010)

1. Mappen `~/pixelpeak/game01/map/{config,data,web,nginx}`.
2. De config genereren:
   ```bash
   sudo docker run --rm --name bluemap-render --user "$(id -u):$(id -g)" \
     --cpus 1 --memory 1g --cap-drop ALL --security-opt no-new-privileges \
     -v ~/pixelpeak/game01/map/config:/app/config -v ~/pixelpeak/game01/map/data:/app/data \
     -v ~/pixelpeak/game01/map/web:/app/web \
     -v /var/lib/docker/volumes/game01_mc-data/_data/world:/app/world:ro \
     ghcr.io/bluemap-minecraft/bluemap:v5.30
   ```
3. De config aanpassen:
   - `core.conf`: `accept-download: true`;
   - nether/end → `*.conf.disabled`;
   - `overworld.conf`: render-mask −512…511.
4. Renderen:
   - `sudo docker compose stop minecraft`;
   - hetzelfde `docker run …` met `-g -r -l /app/data/render.log` toegevoegd;
   - `sudo docker compose start minecraft`.
5. `map/nginx/map.conf` (zie [reverse-proxy.md](../access/reverse-proxy.md) / de repo) + een service `map-web` (`nginxinc/nginx-unprivileged:1.29.8-alpine`, `10.20.27.193:8083:8080`, `read_only`, `tmpfs /tmp`, `cap_drop: ALL`, 256m, 0,25 CPU).
6. edge01: `traefik/dynamic/map.yml`.

**Controles:**
- `du -sh map/web` (≤ 1 GB);
- op game01: `curl` op `/` 200, een tegel met `Content-Encoding: gzip`, `rstate` en `sql.php` 404;
- via Traefik: 200 (nog zonder auth).

---

## 11. Identity (Authentik-UI, ADR-006/007/008/012)

| Stap | Waar in Authentik | Wat |
|---|---|---|
| a | Directory → Groepen | `pp-pending-players`, `pp-playtesters`, `pp-map-viewers`, `pp-media-users`, `pp-it-admins` |
| b | Directory → Gebruikers | de testaccounts uit [identity-access-matrix.md](../access/identity-access-matrix.md) §4 |
| c | Aanpassing → Beleid | Password Policy `pp-password-policy` (12, HIBP 0, zxcvbn 2) |
| d | Flows → nieuw | `pp-enrollment` (Inschrijving, *Require no authentication*), de stages 10–40 (zie [enrollment-lifecycle.md](../access/enrollment-lifecycle.md) §3) |
| e | Outposts → embedded | `authentik_host = http://auth.pixelpeak.test` |
| f | Applicaties | `pp-map` (Proxy, forward auth single, `http://map.pixelpeak.test`), binding `pp-map-viewers`, failure *Don't Pass*, toevoegen aan de outpost |
| g | Flows | `pp-admin-authorization` (Autorisatie) + stage `pp-admin-totp-validate` (alleen TOTP, `seconds=0`, configureren afdwingen) |
| h | Applicaties | `pp-admin` (forward auth single, `http://admin.pixelpeak.test`, flow `pp-admin-authorization`, `hours=1`), binding `pp-it-admins`, toevoegen aan de outpost |
| i | Applicaties | `pp-jellyfin`: OAuth2/OIDC-provider `pp-jellyfin-provider`, **vertrouwelijk**, redirect **Strict** `http://jellyfin.pixelpeak.test/sso/OID/redirect/authentik`, scopes `openid email profile`, binding `pp-media-users`, start-URL `…/sso/OID/start/authentik` |
| j | Jellyfin → Plugins | repository `https://raw.githubusercontent.com/9p4/jellyfin-plugin-sso/manifest-release/manifest.json` → *SSO Authentication* 4.0.0.4 → provider `authentik`, endpoint `http://auth.pixelpeak.test/application/o/pp-jellyfin/`, client-ID/secret (**niet documenteren**), Roles `pp-media-users`, Role Claim `groups`, alleen de testbibliotheek, *Disable HTTPS Discovery* aan |
| k | Jellyfin → Networking | Known proxies `10.20.27.191` |

**edge01:**
- `traefik/dynamic/authentik.yml` (middleware `authentik` + service `authentik-outpost`);
- in `map.yml`/`admin.yml` de middleware `authentik` + een router `*-outpost` (priority 100);
- `jellyfin.yml` met `security-headers-jellyfin` (SAMEORIGIN).

**Controles:** alle tests uit de [acceptance-tests](../testing/acceptance-tests.md) (IAM-*, MAP-*, JEL-*, FAIL-01).

---

## 12. Herstart en herstelcontrole

```bash
# per VM, na een reboot
systemctl is-active docker nftables tailscaled          # (+ pp-docker-user op game01)
sudo docker compose ps                                   # alles Up/healthy
sudo nft list tables                                      # pp_host + de Docker-tabellen
tailscale ip -4
sudo iptables -S DOCKER-USER                              # de sprong naar de eigen chain
```

Getest op 2026-12-07 (game01 + edge01): alles kwam vanzelf terug, zonder manuele actie.

---

## 13. Repo bijwerken met de live configuratie

Kopieer alleen **niet-gevoelige** bestanden. Nooit: `.env`, `map/data/`, `map/web/`, wereld- of volumedata, `*.bak*`.

```bash
# voorbeeld vanaf de laptop (PowerShell/Git Bash), per VM:
scp -r student@10.20.27.191:~/pixelpeak/edge01/{compose.yml,dns,traefik} ./edge01/
scp student@10.20.27.191:/etc/nftables.conf ./edge01/firewall/nftables.conf
scp student@10.20.27.193:~/pixelpeak/game01/compose.yml ./game01/
scp -r student@10.20.27.193:~/pixelpeak/game01/map/{config,nginx} ./game01/world-map/
scp student@10.20.27.193:/etc/nftables.conf ./game01/firewall/nftables.conf
# media01: per dienst uit /srv/pixelpeak/{authentik,jellyfin,join-page}/ (zonder .env)
# daarna: controleren op geheimen
git diff --stat
grep -rniE 'password|secret|token|api_key|itoken|BEGIN .*PRIVATE' edge01 media01 game01
```
