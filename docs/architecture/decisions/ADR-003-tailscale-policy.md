# ADR-003 – Tailscale: tags per VM, minimale grants, policytests

**Status:** aanvaard · **Datum:** 2026-12-03 · **Door:** Tibo

## Context
- §6.4: drie aparte nodes met tags, geen subnetroutes of exit nodes.
- Netwerktoegang tot DNS en Traefik voor elke tailnetgebruiker, zonder applicatierechten.
- Minecraft als enige functionele gebruikersregel.
- De standaardpolicy (`* → *`) laat alles toe.

## Opties
| Optie | Beoordeling |
|---|---|
| een subnetrouter op edge01 | verboden (§6.4), en te breed |
| **een eigen node per VM + tags + grants** | **gekozen** |
| Tailscale SSH | verworpen: SSH blijft via Linux-accounts (§6.4) |

## Beslissing
- `tag:edge`, `tag:media`, `tag:game`; de `tagOwners` = `group:it-admins`.
- Grants:
  - `autogroup:member` → edge 80/53;
  - `group:minecraft` → game 25565;
  - `group:it-admins` → alle tags tcp/22.
- **Geen** grant tussen tags, dus geen laterale beweging.
- `tests` met accept/deny per identiteit (beheerder, playtester, teammate). Tailscale weigert een save als een test faalt.
- Servers met `--accept-dns=false`.

## Gevolgen
- ➕ Least privilege, visibility filtering (de playtester ziet media01 niet), regressiebeveiliging.
- ➖ Traefik → de backends loopt over het labnetwerk, dus `DOCKER-USER` is nodig.
- ➖ Propagatievertraging van enkele seconden (R-14).

## Bewijs
VPN-02/03/04, SEC-02, MC-02 en de zichtbaarheidstabel ([tailscale-policy.md](../../access/tailscale-policy.md)).
