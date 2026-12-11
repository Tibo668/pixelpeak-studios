# game01 – wereldkaart (BlueMap)

Een statische kaart van de wereld, gerenderd met BlueMap en geserveerd door de container `map-web` (nginx) op `10.20.27.193:8083`. Alleen edge01 mag die poort bereiken (`DOCKER-USER`, zie [`scripts/game01/`](../../scripts/game01/)). Gebruikers komen via Traefik + Authentik (`pp-map-viewers`).

## Repo ↔ VM

Op de VM heet deze map `~/pixelpeak/game01/map/`. De `compose.yml` verwijst daarom naar `./map/…`.

| In de repo | Op game01 | Inhoud |
|---|---|---|
| `world-map/config/` | `map/config/` | BlueMap-config (`core.conf`, `maps/`, `storages/`, `webapp.conf`, `webserver.conf`) |
| `world-map/nginx/map.conf` | `map/nginx/map.conf` | nginx-config van `map-web` |
| – (niet in Git) | `map/data/`, `map/web/` | gerenderde tegels en de webapp: worden opnieuw gegenereerd |

## Belangrijkste keuzes

- `core.conf`: `accept-download: true` (BlueMap mag de Minecraft-client downloaden voor de textures).
- Alleen de overworld: `nether.conf.disabled` en `end.conf.disabled`.
- `overworld.conf`: render-mask −512…511, zodat het renderen klein en snel blijft.
- Opslag in bestanden (`storages/file.conf`); `sql.conf` wordt niet gebruikt (leeg wachtwoord, standaardbestand).
- `map.conf`: geen `sql.php`, geen `rstate/`, `live/` geeft 204. Dat is een **statische** kaart zonder live spelersposities (ADR-010).

## Renderen

Zie [installation-runbook §10](../../docs/operations/installation-runbook.md). Kort: Minecraft stoppen → `docker run … bluemap:v5.30 -g -r` → Minecraft weer starten.
