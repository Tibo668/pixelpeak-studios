# ADR-010 – Wereldkaart: een eenmalige BlueMap-render + statische nginx

**Status:** aanvaard · **Datum:** 2026-12-07 · **Door:** Tibo

## Context
§6.10:
- de kaart draait op game01;
- een beperkte zone, één manuele generatie;
- ≤ 1 GB kaart, een webcontainer ≤ 256 MB;
- een renderer ≤ 1 vCPU / 1 GB, en die draait niet tijdens de demo.

game01 heeft 3,3 GiB RAM, waarvan Minecraft tot 2,5 GiB gebruikt.

## Opties
| Optie | Beoordeling |
|---|---|
| een live renderer (BlueMap-plugin/-webserver) | geen vanilla, continu CPU/RAM, een groter aanvalsoppervlak |
| **BlueMap CLI eenmalig (`docker run --rm`, `--cpus 1 --memory 1g`, de wereld read-only) + nginx-unprivileged dat de uitvoer serveert** | **gekozen** |

## Beslissing
- BlueMap `v5.30` (ondersteunt MC 26.x, gecontroleerd in de release notes). Render-mask ±512 blokken, alleen de overworld.
- **Minecraft gestopt tijdens de render:** een consistente wereld, en RAM vrij.
- `nginxinc/nginx-unprivileged:1.29.8-alpine` op `10.20.27.193:8083`:
  - `read_only`, `cap_drop: ALL`, 256 MiB;
  - `gzip_static always`;
  - `sql.php` en `rstate/` → 404, `live/` → 204.
- `DOCKER-USER` (chain `PP-GAME01`): 8083 alleen vanaf 10.20.27.191.

## Gevolgen
- ➕ Statisch = geen applicatielogica die headers vertrouwt; 16 MB kaart.
- ➖ De kaart is een momentopname: een nieuwe render vraagt ± 8 min Minecraft-downtime.
- ➖ `map/data` (de Minecraft-client van Mojang) en `map/web` horen **niet** in Git, alleen `map/config` + `map/nginx`.

## Bewijs
MAP-01/02/03, de reboottest van game01.
