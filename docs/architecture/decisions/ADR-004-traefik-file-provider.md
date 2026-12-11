# ADR-004 – Traefik: file provider, geen `docker.sock`, host-netwerk, dashboard op loopback

**Status:** aanvaard · **Datum:** 2026-12-03 (`ip_nonlocal_bind`: 2026-12-07) · **Door:** Tibo

## Context
- Traefik is het enige webtoegangspunt.
- De backends draaien op **andere** VM's.
- Lokaal en via Tailscale moeten dezelfde routes bestaan.
- Het dashboard mag niet onbeveiligd bereikbaar zijn.

## Opties
| Vraag | Opties | Keuze |
|---|---|---|
| provider | Docker-labels (`docker.sock`) / **file** | **file**: de socket = root op de host, en labels werken niet over VM's heen |
| netwerk | gepubliceerde poorten / **`network_mode: host`** | **host**: rechtstreeks binden op 10.20.27.191 en 100.79.247.2, geen extra NAT-laag |
| dashboard | `api.insecure` / **router op een entrypoint `127.0.0.1:8090`** | **loopback**: IT via een SSH-tunnel |
| versie | `latest`/`v3` / **`v3.8.0`** | vast |

## Beslissing
- Entrypoints `web-lab` (10.20.27.191:80), `web-ts` (100.79.247.2:80), `traefik` (127.0.0.1:8090).
- Statisch `traefik.yml`, dynamisch één bestand per dienst in `dynamic/` (watch).
- `global.aliasHeadersStrategy: delete`, geen versiecheck of statistieken.
- `read_only`, `cap_drop: ALL` + `NET_BIND_SERVICE`, `no-new-privileges`, 256 MiB / 0,5 CPU.
- `net.ipv4.ip_nonlocal_bind=1`, zodat het binden op het Tailscale-IP niet afhangt van de opstartvolgorde.

## Gevolgen
- ➕ Klein aanvalsoppervlak, één plaats voor routing en headers.
- ➖ Single point of failure (R-11); geheugen 66 % (R-12).
- ➖ Back-ups mogen niet in `dynamic/` staan, want die worden mee ingelezen.

## Bewijs
- PRX-01 en PRX-03 (dashboard).
- De reboottest van edge01 + de simulatie met tailscaled gestopt.
