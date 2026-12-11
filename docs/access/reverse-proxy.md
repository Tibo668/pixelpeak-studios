# Reverse proxy: Traefik op edge01 (§6.5)

> Traefik `v3.8.0` is het **enige normale toegangspunt** voor de webapplicaties. Het draait op edge01 via Docker Compose.
> Bestanden op de VM: `~/pixelpeak/edge01/traefik/traefik.yml` (statisch) en `~/pixelpeak/edge01/traefik/dynamic/*.yml` (dynamisch). De repoversie staat in [`edge01/traefik/`](../../edge01/traefik/).

---

## 1. Overzicht

```mermaid
flowchart LR
    IN(["entrypoints web-lab + web-ts<br/>10.20.27.191:80 · 100.79.247.2:80"]):::user
    IN --> R1["join.pixelpeak.test"] --> B1["media01:8081<br/>uitnodigingspagina"]
    IN --> R2["jellyfin.pixelpeak.test"] --> B2["media01:8096<br/>Jellyfin"]
    IN --> R3["auth.pixelpeak.test"] --> B3["media01:9000<br/>Authentik"]
    IN --> R4["admin.pixelpeak.test<br/>🔒 forwardAuth"] --> B4["media01:8082<br/>adminapp"]
    IN --> R5["map.pixelpeak.test<br/>🔒 forwardAuth"] --> B5["game01:8083<br/>wereldkaart"]
    IN --> R6["onbekende host"] --> X["⛔ 404 van Traefik<br/>niets doorgestuurd"]:::deny
    D(["entrypoint traefik<br/>127.0.0.1:8090"]):::user --> R7["dashboard"] --> B7["api@internal<br/>alleen via SSH-tunnel"]

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

- Lees elke rij van links naar rechts: **entrypoint → router (hostname) → backend**.
- 🔒 **forwardAuth**: Traefik vraagt eerst aan de Authentik-outpost (`media01:9000`) of de request door mag. Pas bij `200` gaat de request naar de backend.
- De extra routers `admin-outpost` en `map-outpost` (priority 100) sturen het pad `/outpost.goauthentik.io/` naar diezelfde outpost. Zo werkt de login-callback.

| Hostname | Router | Middlewares | Backend | Beveiliging | Healthcheck |
|---|---|---|---|---|---|
| `join.pixelpeak.test` | `join` | `security-headers` | `media01:8081` | geen login (publiek) | – |
| `jellyfin.pixelpeak.test` | `jellyfin` | `security-headers-jellyfin` | `media01:8096` (`passHostHeader`) | Jellyfin-OIDC via Authentik | `/health` 30 s / 5 s |
| `auth.pixelpeak.test` | `auth` | `security-headers` | `media01:9000` | Authentik-flows; beheer alleen IT | `/-/health/live/` 30 s / 5 s |
| `admin.pixelpeak.test` | `admin` / `admin-outpost` (priority 100) | `security-headers`, `authentik` | `media01:8082` | forward auth + `pp-it-admins` + TOTP | `/` |
| `map.pixelpeak.test` | `map` / `map-outpost` (priority 100) | `security-headers`, `authentik` | `game01:8083` | forward auth + `pp-map-viewers` | `/` 30 s / 5 s |
| (dashboard) | `dashboard` | – | `api@internal` | alleen entrypoint `traefik` op 127.0.0.1 → SSH-tunnel | – |

Elke router luistert op **beide** entrypoints (`web-lab` + `web-ts`). Lokaal en via Tailscale bestaan dus exact dezelfde routes (§6.5). Een onbekende host geeft **404 van Traefik zelf**: er wordt niets doorgestuurd.

---

## 2. Statische vs. dynamische config

| | Statisch: `traefik.yml` | Dynamisch: `dynamic/*.yml` |
|---|---|---|
| Inhoud | entrypoints, provider, logging, `global`, `api`, `ping` | routers, services, middlewares |
| Wanneer gelezen | bij de start (wijziging = herstart) | live (`providers.file.watch: true`) |
| Bestanden | 1 | `join.yml`, `jellyfin.yml`, `auth.yml`, `authentik.yml`, `map.yml`, `admin.yml`, `middlewares.yml`, `dashboard.yml` |

**Valkuil:** de file provider leest **elk** bestand in `dynamic/`. Een back-up (bv. `map.yml.bak`) in die map levert dubbele routers op. Back-ups staan daarom in `~/` (bv. `~/map.yml.bak-auth`).

### 2.1 Kernfragmenten van de statische config

```yaml
global:
  checkNewVersion: false         # geen update-check vanuit de DMZ
  sendAnonymousUsage: false
  aliasHeadersStrategy: delete   # X_authentik_user ≈ X-authentik-user → verwijderen (anti-spoofing)

entryPoints:
  web-lab: { address: "10.20.27.191:80" }
  web-ts:  { address: "100.79.247.2:80" }
  traefik: { address: "127.0.0.1:8090" }

providers:
  file: { directory: /etc/traefik/dynamic, watch: true }   # GEEN docker.sock

accessLog:
  format: json
  fields:
    defaultMode: keep
    names:
      RequestPath: drop          # pad + query niet loggen (tokens in de URL, zie het incident)
    headers:
      defaultMode: drop          # geen cookies of Authorization in de log
```

### 2.2 Container (Compose)

| Instelling | Waarde | Waarom |
|---|---|---|
| image | `traefik:v3.8.0` | volledig vast, geen `latest`/`v3` |
| `network_mode: host` | – | binden op het echte lab- en Tailscale-adres; het verkeer loopt via de **input**-chain van `pp_host` |
| geen `docker.sock` | – | socket = root op de host; de backends staan toch op andere VM's |
| hardening | `read_only`, `cap_drop: ALL` + `NET_BIND_SERVICE`, `no-new-privileges` | minimaal aanvalsoppervlak |
| limieten | `mem_limit: 256m`, `cpus: 0.5` | resourcebudget (zie R-12: 66 % in gebruik tijdens het streamen) |
| healthcheck | `traefik healthcheck --ping` | – |
| `restart` | `unless-stopped` | – |

**Bind op een Tailscale-IP vóór Tailscale klaar is:**
- `net.ipv4.ip_nonlocal_bind = 1` in `/etc/sysctl.d/90-pixelpeak-nonlocal-bind.conf`.
- Traefik en CoreDNS kunnen daardoor op 100.79.247.2 luisteren, ook als `tailscaled` het adres nog niet heeft toegekend.
- Getest door `tailscaled` te stoppen en Traefik en CoreDNS te herstarten: ze luisteren toch. Na de start van `tailscaled` → 200.

---

## 3. Forward auth (kaart en adminapp)

```yaml
# dynamic/authentik.yml
http:
  middlewares:
    authentik:
      forwardAuth:
        address: "http://10.20.27.192:9000/outpost.goauthentik.io/auth/traefik"
        trustForwardHeader: false
        authResponseHeaders:
          - X-authentik-username
          - X-authentik-groups
          - X-authentik-email
          - X-authentik-name
          - X-authentik-uid
  services:
    authentik-outpost:
      loadBalancer:
        servers:
          - url: "http://10.20.27.192:9000"
```

```yaml
# dynamic/map.yml (admin.yml is hetzelfde patroon, met de backend 10.20.27.192:8082)
http:
  routers:
    map:
      rule: "Host(`map.pixelpeak.test`)"
      entryPoints: [web-lab, web-ts]
      middlewares: [security-headers, authentik]
      service: map
    map-outpost:
      rule: "Host(`map.pixelpeak.test`) && PathPrefix(`/outpost.goauthentik.io/`)"
      priority: 100
      entryPoints: [web-lab, web-ts]
      service: authentik-outpost
  services:
    map:
      loadBalancer:
        servers:
          - url: "http://10.20.27.193:8083"
        healthCheck: { path: /, interval: 30s, timeout: 5s }
```

| Keuze | Waarom |
|---|---|
| `trustForwardHeader: false` | Traefik zet `X-Forwarded-*` zelf en neemt die van de client niet over. Niemand kan de outpost misleiden over de host of URL (IAM-02) |
| `authResponseHeaders` (whitelist) | alleen deze headers gaan van Authentik naar de backend, en ze **overschrijven** een gelijknamige clientheader |
| router `*-outpost` met **priority 100** | vangt `/outpost.goauthentik.io/callback` op. Zonder die router zit de callback zelf achter forward auth en krijg je een loginlus |
| outpost-instelling `authentik_host = http://auth.pixelpeak.test` | daarheen stuurt de outpost de browser. Met het backend-IP zou de browser langs Traefik heen gaan, en na M5 dood lopen |
| fail closed | antwoordt de outpost niet, dan geeft Traefik **500** en stuurt het **niets** door (FAIL-01) |

---

## 4. Security headers

| Header | `security-headers` | `security-headers-jellyfin` | Waarom |
|---|---|---|---|
| `X-Frame-Options` | `DENY` (`frameDeny`) | **`SAMEORIGIN`** | tegen clickjacking. Het SSO-plugin van Jellyfin laadt Jellyfin in een iframe van dezelfde site, en `DENY` brak de login |
| `X-Content-Type-Options` | `nosniff` | `nosniff` | geen MIME-sniffing |
| `Referrer-Policy` | `strict-origin-when-cross-origin` | idem | geen volledige URL's naar andere sites |
| `Permissions-Policy` | `camera=(), microphone=(), geolocation=()` | idem | geen gevoelige browser-API's |
| `Server`, `X-Powered-By` | leeg (verwijderd) | leeg | geen versie-informatie |

**Bewust niet:**
- **HSTS:** het lab gebruikt HTTP en HSTS hoort bij HTTPS.
- **Een strenge CSP:** die breekt Jellyfin en Authentik.

§6.5 vraagt headers "waar ze de applicatie niet breken", dus beoordelen we dat per route.

**Controle:** `jellyfin.` → `X-Frame-Options: SAMEORIGIN`, `map.` → `DENY`.

---

## 5. Jellyfin-specifiek

| Eis (§6.5) | Invulling | Bewijs |
|---|---|---|
| WebSockets | Traefik ondersteunt de upgrade standaard | `ws://jellyfin.pixelpeak.test/socket?…` → `101 Switching Protocols` |
| forwarded headers | Traefik zet `X-Forwarded-For`/`-Proto`/`-Host`; `passHostHeader: true` | – |
| Known proxies | in Jellyfin → Networking → Known proxies = `10.20.27.191` | ✅ ingesteld (2026-12-10, Mathiss). Zonder die instelling ziet Jellyfin elke client als 10.20.27.191 (R-15) |
| direct play | geen transcoding: 1,44 % CPU tijdens het afspelen | PVE-01 |
| OIDC-backchannel | de Jellyfin-container resolvet `auth.pixelpeak.test` → 10.20.27.191 (`extra_hosts`) en gaat dus ook via Traefik. De issuer is identiek voor browser en server | JEL-01 |

---

## 6. Logging en troubleshooting

- **Access log:** JSON, **zonder `RequestPath`** en zonder headers. Er staan dus geen `api_key`-tokens of cookies in. Wel bruikbaar: `RouterName`, `ServiceName`, `entryPointName`, `ClientHost`, `RequestHost`, `DownstreamStatus`, duur.
- **Waarom geen pad?** Jellyfin zet het sessietoken in de WebSocket-URL. Zie het [incidentrapport](../operations/incident-report.md) §A.
- **Afweging:** het exacte pad staat nog in de log van de backend zelf.

**Methodisch een foute route onderzoeken:**

```mermaid
flowchart TD
    A["Symptoom: site X werkt niet"] --> B{"Resolve-DnsName X<br/>juist IP?"}
    B -- nee --> B1["Split DNS / CoreDNS-view / NRPT controleren"]
    B -- ja --> C{"Test-NetConnection edge:80?"}
    C -- nee --> C1["Tailscale-policy / pp_host / Traefik luistert? (ss -tlnp)"]
    C -- ja --> D{"curl -sI -H 'Host: X' http://edge/<br/>welke status?"}
    D -- 404 --> D1["geen router: Host-regel / bestand in dynamic/ / docker logs traefik"]
    D -- "502/503" --> D2["backend onbereikbaar of unhealthy:<br/>vanaf edge01 curl naar de backend, DOCKER-USER, container health"]
    D -- 500 --> D3["forwardAuth faalt: outpost bereikbaar?<br/>curl :9000/outpost.goauthentik.io/auth/traefik,<br/>Authentik /-/health/ready/"]
    D -- 302 --> D4["normaal voor een beschermde route.<br/>In de browser: weigering? → groepsbinding"]
    D -- 200 --> D5["Traefik OK → probleem in de app of de browser (cache!)"]
```

Commando's: `sudo docker logs traefik --since 10m`. Het dashboard bekijk je via `ssh -L 8090:127.0.0.1:8090 student@10.20.27.191` → `http://localhost:8090/dashboard/`.

---

## 7. Dashboard

| Maatregel | Bewijs |
|---|---|
| alleen het entrypoint `traefik` op **127.0.0.1:8090**, geen `api.insecure` | `ss -tlnp`: alleen `127.0.0.1:8090` |
| niet via de publieke entrypoints | `-H "Host: jellyfin…" /dashboard/` → 404 (router jellyfin, geen dashboard) |
| niet vanaf het lab of Tailscale | `Test-NetConnection` 8090 → False (beide paden) |
| IT via een SSH-tunnel | dashboard zichtbaar: alle routers *Success*, 0 warnings, 0 errors |

---

## 8. Bekende beperkingen

| # | Beperking | Zie |
|---|---|---|
| 1 | HTTP zonder TLS: tokens en cookies onversleuteld op het lab/tailnet-segment (het tailnet zelf is wel WireGuard-versleuteld) | R-06 |
| 2 | één Traefik-instantie = single point of failure | R-11 |
| 3 | geheugen 170/256 MiB tijdens het streamen | R-12 |
| 4 | de health check van `auth` op `/-/health/live/` ziet een DB-probleem niet; beter `/-/health/ready/` | incident §B, R-10 |
| 5 | de `101`-respons van de WebSocket bevat nog `Server: Kestrel` (geen versienummer) | laag risico |
