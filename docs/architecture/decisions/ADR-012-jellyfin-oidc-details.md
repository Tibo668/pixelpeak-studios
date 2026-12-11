# ADR-012 – Jellyfin-OIDC: `extra_hosts`, SAMEORIGIN per route, de SSO-start-URL

**Status:** aanvaard · **Datum:** 2026-12-08 · **Door:** Tibo, met akkoord van de teammate (zijn VM)

## Context
Bij de OIDC-koppeling doken drie problemen op.

| Probleem | Oorzaak |
|---|---|
| de Jellyfin-container kon `auth.pixelpeak.test` niet resolven (`curl` → 000) | media01 gebruikt de CoreDNS van edge01 niet |
| de login bleef hangen op "Logging in…" | `X-Frame-Options: DENY` blokkeerde de iframe van dezelfde site, die het plugin gebruikt |
| de tegel in Authentik gaf een tweede Jellyfin-login | de start-URL was `/`, niet de SSO-start |

## Beslissing
1. `extra_hosts: "auth.pixelpeak.test:10.20.27.191"`, alleen in de Jellyfin-container. Het backchannel loopt dus **via Traefik**, zodat de **issuer** voor de browser en de server identiek is (`http://auth.pixelpeak.test/application/o/pp-jellyfin/`). Rechtstreeks naar :9000 zou de issuer breken en het M5-ontwerp omzeilen.
2. Een eigen middleware `security-headers-jellyfin` met `customFrameOptionsValue: SAMEORIGIN`. Alleen voor de Jellyfin-route; alle andere routes blijven `DENY`.
3. De start-URL van de applicatie: `http://jellyfin.pixelpeak.test/sso/OID/start/authentik`, voor echte SSO.
4. De plugininstelling "Disable OpenID HTTPS Discovery" **aan**, omdat het lab geen TLS heeft (R-06).

## Gevolgen
- ➕ Een werkende authorization code flow + SSO; de clickjacking-bescherming blijft tegen andere sites.
- ➖ Een onversleutelde token-uitwisseling op het labsegment (R-06).

## Bewijs
JEL-01a/b, JEL-02, VPN-01. `curl -I`: jellyfin `SAMEORIGIN`, map `DENY`.
