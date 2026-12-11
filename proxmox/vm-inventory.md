# VM-inventaris

> De stand op 2026-12-10. Alle VM's zijn zelf gebouwd vanaf de Debian 13 netinst-ISO, via één basis-VM en drie *Full Clones*.

## 1. VM's

| ID | Naam | OS | vCPU | RAM | Ballooning | Disk (`local-zfs`) | NIC | LAN-IP | Tailscale | Tag | Status |
|---|---|---|---:|---:|---|---:|---|---|---|---|---|
| 101 | `edge01` | Debian 13.8 (trixie), kernel 6.12 | 1 | 1536 MiB | uit | 10 GiB (met swap-partitie) | VirtIO → `vmbr0` (`ens18`) | 10.20.27.191/16 | 100.79.247.2 | `tag:edge` | draait |
| 102 | `media01` | idem | 2 | 5632 MiB | uit | 28 GiB (geen swap) | idem | 10.20.27.192/16 | 100.95.194.38 | `tag:media` | draait |
| 103 | `game01` | idem | 2 | 3584 MiB | uit | 12 GiB (geen swap) | idem | 10.20.27.193/16 | 100.84.147.116 | `tag:game` | draait |
| ~~9000~~ | ~~`debian-base`~~ | – | – | – | – | – | – | (.194) | – | – | **verwijderd** op 2026-12-02 |

**Gemeenschappelijke VM-instellingen:**
- SeaBIOS / i440fx, CPU-type `x86-64-v2-AES`;
- VirtIO SCSI single, `discard` + `iothread`;
- QEMU Guest Agent aan;
- **geen snapshots**.

## 2. Software per VM

| Component | edge01 | media01 | game01 |
|---|---|---|---|
| Docker Engine / Compose | 29.10.1 / v5.8.1 | 29.10.1 / v5.8.1 | 29.10.1 / v5.8.1 |
| Tailscale | 1.106.3 | 1.106.3 | 1.106.3 |
| nftables (`inet pp_host`) | ✅ | ✅ | ✅ |
| SSH-hardening (`10-pixelpeak.conf`) | ✅ | ✅ | ✅ |
| extra | `ip_nonlocal_bind=1` | `docker-user-firewall.service` (M5, chain `PP_MEDIA_BACKENDS`) | `pp-docker-user.service` (chain `PP-GAME01`) |

## 3. Containers (vaste image-tags)

| VM | Container | Image | Gepubliceerd op |
|---|---|---|---|
| edge01 | `traefik` | `traefik:v3.8.0` | host-netwerk: 10.20.27.191:80, 100.79.247.2:80, 127.0.0.1:8090 |
| edge01 | `dns` | `coredns/coredns:1.15.0` | host-netwerk: :53 tcp/udp op .191 en 100.79.247.2 |
| media01 | `authentik-server` | `ghcr.io/goauthentik/server:2025.10.0` | 10.20.27.192:9000 (9443 niet gepubliceerd sinds 2026-12-10) |
| media01 | `authentik-worker` | idem (worker) | – |
| media01 | `postgresql` | `postgres:17-alpine` | **niet** (internal net) |
| media01 | `redis` | `redis:7-alpine` | **niet** |
| media01 | `jellyfin` | `jellyfin/jellyfin:10.11.3` (+ SSO-plugin 4.0.0.4) | 10.20.27.192:8096 |
| media01 | `join-page` | `nginx@sha256:5616…30de` (vastgepind op digest, 2026-12-10) | 10.20.27.192:8081 → 80 |
| media01 | `adminapp` | Python header lab (`PixelPeakHeaderLab/1.0`, Python 3.13) | 10.20.27.192:8082 |
| game01 | `minecraft` | `itzg/minecraft-server:2026.11.1-java25` (vanilla 26.3) | 0.0.0.0:25565 |
| game01 | `map-web` | `nginxinc/nginx-unprivileged:1.29.8-alpine` | 10.20.27.193:8083 → 8080 |
| game01 | (eenmalig) BlueMap-renderer | `ghcr.io/bluemap-minecraft/bluemap:v5.30` | geen (CLI, `--rm`) |

## 4. Listenerinventaris

| VM | Vóór de installatie van de diensten (`sudo ss -tulpn`) | Nu |
|---|---|---|
| edge01 | alleen 22 | 22, 53 (.191 + 100.79.247.2), 80 (.191 + 100.79.247.2), 127.0.0.1:8090, 41641/udp |
| media01 | alleen 22 | 22, 10.20.27.192:{8081, 8082, 8096, 9000}, 41641/udp. **Geen** 5432 of 6379 |
| game01 | alleen 22 | 22, *:25565, 10.20.27.193:8083, 41641/udp. **Geen** 25575 |

## 5. Bestandslocaties op de VM's

| Wat | Pad |
|---|---|
| SSH-hardening | `/etc/ssh/sshd_config.d/10-pixelpeak.conf` |
| host-firewall | `/etc/nftables.conf` + `/etc/systemd/system/nftables.service.d/override.conf` |
| edge01 Compose, DNS, Traefik | `~/pixelpeak/edge01/` (`compose.yml`, `dns/`, `traefik/`) |
| edge01 sysctl | `/etc/sysctl.d/90-pixelpeak-nonlocal-bind.conf` |
| media01 Authentik | `/srv/pixelpeak/authentik/` (`.env` **niet in Git**) |
| media01 Jellyfin | `/srv/pixelpeak/jellyfin/` |
| media01 join-page | `/srv/pixelpeak/join-page/` |
| game01 Compose (Minecraft + kaart) | `~/pixelpeak/game01/` (`compose.yml`, `.env` **niet in Git**, `map/config`, `map/nginx`) |
| game01 DOCKER-USER | `/usr/local/sbin/pp-docker-user.sh` + `/etc/systemd/system/pp-docker-user.service` |
