# game01 – Minecraft-server

De server wordt volledig ingesteld met omgevingsvariabelen in [`../compose.yml`](../compose.yml) (image `itzg/minecraft-server`). Er zijn geen aparte configbestanden.

| Instelling | Waarde | Waarom |
|---|---|---|
| image | `itzg/minecraft-server:2026.11.1-java25` | vaste tag, geen `latest` |
| `VERSION` | `26.3` | vastgelegde Minecraft-versie |
| `ONLINE_MODE` | `TRUE` | alleen echte Minecraft-accounts |
| `ENABLE_WHITELIST` + `ENFORCE_WHITELIST` | `TRUE` | alleen goedgekeurde spelers; wie verwijderd wordt, wordt meteen gekickt |
| `WHITELIST` | `${MC_WHITELIST}` uit `.env` | spelersnamen staan **niet** in Git |
| `EXISTING_WHITELIST_FILE` | `SYNCHRONIZE` | de `.env` is de enige waarheid, ook bij verwijderen |
| `ENABLE_RCON` | `FALSE` | geen beheerpoort 25575 |
| poort | `25565:25565` | alleen de spelpoort, rechtstreeks (geen Traefik: Minecraft is geen HTTP) |
| limieten | `mem_limit: 2560m`, `cpus: 1.5`, heap `2G` | ruimte voor het OS en de kaart |
| `MAX_PLAYERS` | `5` | kleine playtestgroep |

## Wat niet in Git staat

- `.env` (met `MC_WHITELIST`);
- de wereld en `whitelist.json`/`ops.json`: die zitten in het Docker-volume `mc-data`.

## Starten

```bash
cd ~/pixelpeak/game01
# .env aanmaken met MC_WHITELIST=<speler1>,<speler2>
chmod 600 .env
sudo docker compose up -d
sudo docker compose logs -f minecraft    # wachten op "Done"
```

Toegang via Tailscale (`group:minecraft`) en de lab-route: zie [tailscale-policy.md](../../docs/access/tailscale-policy.md) en [ADR-009](../../docs/architecture/decisions/ADR-009-minecraft-whitelist-rcon.md).
