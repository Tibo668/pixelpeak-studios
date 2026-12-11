# ADR-005 – Access log zonder pad en zonder headers

**Status:** aanvaard (na een incident) · **Datum:** 2026-12-03 · **Door:** Tibo

## Context
§6.5 vraagt accesslogging **zonder** gevoelige Jellyfin-URL's of tokens onnodig te bewaren. Jellyfin zet het sessietoken (`api_key`) in de WebSocket-URL. De standaard-CLF-log schreef dat token weg (5 regels). Zie het [incidentrapport](../../operations/incident-report.md) §A.

## Opties
| Optie | Beoordeling |
|---|---|
| geen access log | verworpen: geen troubleshooting of bewijs meer |
| een filter alleen op `api_key` | fragiel: andere apps of parameters (`code=`, `state=`, `itoken`) lekken nog |
| **JSON, `RequestPath: drop`, `headers.defaultMode: drop`** | **gekozen**: router, service, host, entrypoint en status blijven bruikbaar |

## Gevolgen
- ➕ Geen tokens, cookies of OIDC-codes in de logs.
- ➖ Het exacte pad staat niet meer in de Traefik-log. Dat is een aanvaardbare afweging: het staat nog in de log van de backend.

## Bewijs
`grep -c 'api_key='` = 0 na een nieuwe sessie; `grep -c '"RequestPath"'` = 0.
