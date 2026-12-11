# ADR-006 – OIDC voor Jellyfin, forward auth voor de kaart en de adminapp

**Status:** aanvaard · **Datum:** 2026-12-08 · **Door:** Tibo (OIDC samen met de teammate)

## Context
- §6.8: Jellyfin via Authentik-OIDC.
- §6.9/§6.10: de adminapp en de kaart via forward auth.
- De apps verschillen: Jellyfin heeft eigen gebruikers, de kaart is statisch, en de adminapp heeft geen login.

## Beslissing
| Dienst | Mechanisme | Waarom |
|---|---|---|
| Jellyfin | OAuth2/OIDC (authorization code flow), een **vertrouwelijke client**, een **strikte** redirect-URI `…/sso/OID/redirect/authentik`, scopes `openid email profile` (de claim `groups`), binding `pp-media-users` + plugin-Roles | Jellyfin heeft een eigen gebruikersmodel nodig (rechten, bibliotheek, geschiedenis) |
| kaart, adminapp | Proxy provider in **forward auth (single application)**, embedded outpost op media01:9000, Traefik-middleware `forwardAuth` met `trustForwardHeader: false` + `authResponseHeaders`, een outpost-callbackrouter met priority 100 | de app weet niets van login; Traefik dwingt af vóór elke request |
| outpost | **embedded**, geen aparte container, `authentik_host = http://auth.pixelpeak.test` | geen `docker.sock` op de worker nodig, minder RAM; redirects via Traefik |

## Gevolgen
- ➕ Één IdP, SSO over de diensten, centrale audit.
- ➕ Fail closed: zonder IdP geen toegang (FAIL-01).
- ➖ Een bestaande Jellyfin-sessie overleeft een deactivering (R-09).
- ➖ Het plugin is gearchiveerd (R-02).

## Bewijs
JEL-01/02, MAP-01/02/03, IAM-01/02, FAIL-01.
