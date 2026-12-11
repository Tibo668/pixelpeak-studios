# Resourcebudget (§4.1, §5.1)

> **De harde grens** is de buitenste Proxmox-machine van de groep: **5 cores, ± 15 GB RAM, 75 GB opslag**. Daarvan moet minstens **15 GB vrije opslag** overblijven. Er is geen geheugenovercommit die de host laat swappen.

---

## 1. De Proxmox-host (gemeten op 2026-12-01)

| Gegeven | Waarde |
|---|---|
| Node / versie | `EnterpriseNetworking`, pve-manager 9.2.2, kernel 7.0.2-6-pve |
| CPU | 5 × Intel Core (Broadwell), 1 socket. De host zelf is een VM → **geneste virtualisatie** (werkt, KVM) |
| RAM | 14,57 GiB totaal, ± 2,09 GiB door de host zelf |
| Opslag | `local-zfs`, 71,69 GiB |
| Swap | geen |

---

## 2. Toewijzing per VM (gepland = werkelijk)

| VM | ID | vCPU | RAM | Ballooning | Disk | Richtwaarde §5.1 |
|---|---|---:|---:|---|---:|---|
| `edge01` | 101 | 1 | 1536 MiB | uit | 10 GiB | 1 vCPU, 1,5 GB, 10 GB |
| `media01` | 102 | 2 | 5632 MiB | uit | 28 GiB | 2 vCPU, 5,5 GB, 28 GB |
| `game01` | 103 | 2 | 3584 MiB | uit | 12 GiB | 2 vCPU, 3,5 GB, 12 GB |
| **Totaal** | | **5** | **10,5 GiB** | | **50 GiB** | **5 / 10,5 GB / 50 GB** |
| Over voor de host | | 0 vCPU exclusief (gedeeld) | ± 4 GiB | | ± 21 GiB, waarvan ± 17 GiB vrij na thin provisioning en ISO | ≥ 15 GB vrij ✅ |

**Keuzes:**
- **Ballooning uit** (`balloon=0`): geen geheugenovercommit (§4.1). Elke VM krijgt vast RAM.
- **Geen swap** op media01 en game01: swap-partitie verwijderd om de root-partitie te laten groeien. De containers hebben geheugenlimieten, en swap op een virtuele ZFS-schijf vertraagt.
- **Thin provisioning** op ZFS (`discard` aan): de werkelijke schijfbezetting is kleiner dan 50 GiB.
- **De basis-VM 9000 is verwijderd** na het klonen (geen onnodige VM's). Er zijn **geen snapshots**.
- **Afwijking gevonden en opgelost:** de klonen hadden 1 vCPU in plaats van 2 (de cores van de basis-VM mee gekloond). Cores = 2 + een koude start, gecontroleerd met `nproc` in de VM.

---

## 3. Limieten per container

| VM | Container | CPU-limiet | RAM-limiet | Eis uit de opdracht |
|---|---|---:|---:|---|
| edge01 | traefik | 0,5 | 256 MiB | – |
| edge01 | dns (CoreDNS) | 0,25 | 64 MiB | – |
| media01 | jellyfin | ⏳ waarde bevestigen in de compose van media01 | 1 GiB | §6.2: CPU- en RAM-limiet verplicht |
| media01 | authentik-server / -worker | – | 1,5 GiB elk | – |
| media01 | postgresql | – | 1 GiB | – |
| media01 | redis | – | 256 MiB | – |
| media01 | adminapp | – | 128 MiB | – |
| media01 | join-page | – | 128 MiB | – |
| game01 | minecraft | 1,5 | 2,5 GiB (heap 2 GB) | §6.11: heap ≤ 2 GB, container ≤ 2,5 GB |
| game01 | map-web | 0,25 | 256 MiB | §6.10: ≤ 256 MB |
| game01 | BlueMap-renderer (eenmalig, `docker run --rm`) | 1 | 1 GiB | §6.10: ≤ 1 vCPU / 1 GB, niet tijdens de demo |

De limieten van media01 zijn overgenomen uit `docker stats` (2026-12-10). De exacte CPU-waarden staan in de Compose-file van media01.

---

## 4. Metingen

### 4.1 Nulmeting (2026-12-03 / 2026-12-07, zonder belasting)

| VM | RAM beschikbaar | Disk vrij | Opmerking |
|---|---|---|---|
| media01 | 4,9 / 5,3 GiB | 25 / 28 GB | vóór Authentik |
| game01 | 2,9 / 3,3 GiB | 9,5 / 12 GB | Minecraft idle: 0,84 % CPU, 1012 MiB |

### 4.2 Minecraft met 1 speler (2026-12-03)

| Toestand | CPU | RAM / limiet |
|---|---|---|
| idle | 0,84 % | 1012 MiB / 2,5 GiB |
| 1 speler, rondlopen | 49,7 % (± 0,5 core) | 1,34 GiB / 2,5 GiB |

`Can't keep up` alleen bij het genereren van de eerste chunks (geneste VM, `cpus: 1.5`). Geen constante overbelasting.

### 4.3 PVE-01 onder belasting (2026-12-10: Jellyfin speelt af + Minecraft draait)

| VM | Load 1/5/15 | RAM gebruikt / totaal | RAM beschikbaar | Disk |
|---|---|---|---:|---|
| edge01 | 0,11 / 0,04 / 0,01 | 394 / 1469 MiB (27 %) | 1075 MiB | 2,1 / 9,2 GB (24 %) |
| media01 | 0,35 / 0,35 / 0,42 | 1965 / 5427 MiB (36 %) | 3461 MiB | 6,3 / 28 GB (24 %) |
| game01 | 1,13 / 0,50 / 0,28 | 1997 / 3417 MiB (58 %) | 1420 MiB | 3,6 / 12 GB (33 %) |
| **Totaal** | – | **± 4,3 / 10,1 GiB** | – | **12 / 49 GB** |

| Container | CPU | RAM / limiet |
|---|---:|---|
| traefik | 0,27 % | **170 / 256 MiB (66 %)** ⚠️ |
| dns | 0,06 % | 22 / 64 MiB |
| authentik-server | 2,4 % | 541 MiB / 1,5 GiB |
| authentik-worker | 0,4 % | 517 MiB / 1,5 GiB |
| jellyfin (tijdens het afspelen) | **1,44 %** | 416 MiB / 1 GiB |
| postgresql | – | 69 MiB / 1 GiB |
| redis | – | 18 / 256 MiB |
| adminapp | – | 26 / 128 MiB |
| join-page | – | 10 / 128 MiB |
| minecraft | 27,8 % | 1,51 / 2,5 GiB |
| map-web | – | 11 / 256 MiB |

**Conclusies:**
- **Binnen het budget** op CPU, RAM en disk (PVE-01 PASS).
- **Direct play:** Jellyfin gebruikt 1,44 % CPU, dus er wordt niet getranscodeerd. Transcoding zou de 2 vCPU's van media01 grotendeels opeisen.
- **Aandachtspunt:** Traefik zit op 66 % van zijn limiet (R-12). Er is ruimte om de limiet naar 384 MiB te verhogen.
- **game01** heeft het hoogste relatieve RAM-gebruik (de JVM). De kaartrenderer draait daarom alleen met Minecraft **gestopt** (2,5 + 1 GB past niet naast elkaar in 3,3 GiB).

### 4.4 Kaart

| Meting | Waarde |
|---|---|
| wereldgrootte | 9,7 MB |
| render (render-mask ± 512 blokken, 1 vCPU, 1 GB) | ± 7 min 24 s |
| kaart op schijf (`map/web`) | **16 MB** (limiet 1 GB) |
| Minecraft-downtime voor de render | ± 8 min (manueel, eenmalig) |

---

## 5. Hoe meten (herhaalbaar)

```bash
echo "== $(hostname) $(date '+%F %T') =="; nproc; uptime; free -m | head -2; df -h / | tail -1
sudo docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}'
```

In Proxmox: *Datacenter → node → Summary*, en per VM: *Summary* (CPU, RAM, disk-I/O-grafiek).
