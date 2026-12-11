# Securityzones en toegangsregelmatrix (§6.3)

> **Kernidee:** netwerktoegang ≠ applicatietoegang. Elke stroom wordt op een **benoemd enforcement point** toegelaten of geweigerd. Wat niet expliciet toegelaten is, wordt geweigerd: **deny by omission**.

---

## 1. Zones

Het lab heeft **geen VLAN's of routers** tussen de VM's (§5.2: één bridge `vmbr0`, één L2-netwerk). De zones zijn daarom **logisch**. De grenzen worden afgedwongen door:
- de Tailscale-policy;
- de host-firewall `pp_host` (nftables);
- `DOCKER-USER`;
- Traefik;
- Authentik.

| Zone | Inhoud in dit project | Hoe herkenbaar (identiteit of adres) |
|---|---|---|
| **Guest** | niet-vertrouwde toestellen | **geen** tailnet-lidmaatschap en **geen** toegang tot het labnetwerk (geen schoolnetwerk of school-VPN) |
| **Staff** | gewone medewerkers en playtesters | tailnetlid (`autogroup:member`) of labclient, **zonder** `group:it-admins` / `pp-it-admins` |
| **IT** | beheerderswerkstations | Tailscale `group:it-admins` + Authentik `pp-it-admins` (+ het labpad voor SSH) |
| **DMZ/edge** | Traefik + CoreDNS | `edge01` 10.20.27.191 / 100.79.247.2 (`tag:edge`) |
| **Media services** | Jellyfin, Authentik (+ PostgreSQL, Redis, worker), adminapp, uitnodigingspagina | `media01` 10.20.27.192 / 100.95.194.38 (`tag:media`) |
| **Game** | Minecraft, kaartbackend | `game01` 10.20.27.193 / 100.84.147.116 (`tag:game`) |
| **Management** | SSH (22) op de drie VM's, het Traefik-dashboard (127.0.0.1:8090), de Authentik-beheerinterface (`/if/admin/`), de adminapp, de Proxmox-UI | – |

**"Publiek" voor de uitnodigingspagina (§3.4, §6.5):**
- elke testclient in het labnetwerk `10.20.0.0/16` en via het school-VPN (komt binnen als `10.21.x.x`);
- elk tailnetlid.

Er is **geen** publicatie op het internet.

### 1.1 Zonediagram met de trust boundaries

```mermaid
flowchart TD
    G(["Guest<br/>onbekend toestel"]):::deny
    S(["medewerker / playtester<br/>lab of tailnet"]):::user
    I(["IT-beheerder<br/>lab of tailnet"]):::user

    subgraph EDGE["DMZ/edge · edge01"]
        T["Traefik :80 + CoreDNS :53"]
    end
    subgraph MEDIA["Media services · media01"]
        J["Jellyfin · Authentik ·<br/>adminapp · uitnodigingspagina"]
        P[("PostgreSQL<br/>internal net")]
    end
    subgraph GAME["Game · game01"]
        M["Minecraft :25565"]
        K["wereldkaart :8083"]
    end
    subgraph MGMT["Management"]
        SSH["SSH :22 op de drie VM's<br/>Traefik-dashboard via SSH-tunnel"]
    end

    G -.->|"⛔ geen route, geen tailnet"| T
    S -->|"80 + 53"| T
    I -->|"80 + 53"| T
    T -->|"alleen vanaf edge01"| J
    T -->|"alleen vanaf edge01"| K
    J --- P
    S -->|"25565: lab, of tailnet<br/>als group:minecraft"| M
    I -->|"22: group:it-admins"| SSH
    S -.->|"⛔ 22, 8090, backendpoorten"| MGMT

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

Trust boundaries:
1. **client ↔ edge01**: hier beslissen Tailscale en `pp_host` over de netwerktoegang.
2. **edge01 ↔ backends**: alleen 10.20.27.191 mag naar de backendpoorten (`DOCKER-USER`).
3. **applicatie**: Authentik en de whitelist beslissen wie de dienst mag gebruiken.
4. **media01-intern**: PostgreSQL zit in een Docker-netwerk met `internal: true`.

---

## 2. Toegangsregelmatrix (≥ 12 stromen)

Legende actie: ✅ toelaten · ⛔ weigeren · 🔐 toelaten **na** authenticatie/autorisatie.

| # | Bron | Doel | Protocol/poort | Actie | Reden | Enforcement point(s) | Test-ID |
|---|---|---|---|---|---|---|---|
| F01 | Guest | elke interne zone (edge01, media01, game01) | alles | ⛔ | niet-vertrouwd toestel | Tailscale (alleen geauthenticeerde nodes, geen subnetrouter); labadressen niet gerouteerd vanaf het internet | SEC-01 |
| F02 | Staff (tailnetlid) | edge01 Traefik | TCP/80 (via `100.79.247.2`) | ✅ | webtoegangspunt; Authentik beslist verder | Tailscale-grant `autogroup:member` → `tag:edge` tcp:80; `pp_host` `iifname tailscale0 tcp dport 80` | PRX-01, VPN-04 |
| F03 | Staff (lab) | edge01 Traefik | TCP/80 (via `10.20.27.191`) | ✅ | lokale labgebruikers | `pp_host`: 80 vanaf 10.20.0.0/16 en 10.21.0.0/16 | PRX-01, WEB-01 |
| F04 | Staff / IT (lab + tailnet) | edge01 CoreDNS | UDP+TCP/53 | ✅ | interne namen (Split DNS); alleen de zone `pixelpeak.test`, de rest REFUSED | Tailscale-grant tcp/udp 53; `pp_host` 53; CoreDNS-zone | DNS-01 |
| F05 | iedereen met webtoegang | `join.pixelpeak.test` → media01:8081 | HTTP/80 → 8081 | ✅ (geen login) | publieke uitnodigingspagina, zonder backendlogica | Traefik-router `join`; backend alleen via edge01 | WEB-01, WEB-02 |
| F06 | Staff | `jellyfin.pixelpeak.test` → media01:8096 | HTTP/80 → 8096 | 🔐 `pp-media-users` | mediaserver voor medewerkers | Traefik → Jellyfin-OIDC → Authentik-binding + plugin-Roles | JEL-01, JEL-02, VPN-01 |
| F07 | Staff | `map.pixelpeak.test` → game01:8083 | HTTP/80 → 8083 | 🔐 `pp-map-viewers` | kaart alleen voor de bedoelde groep | Traefik forwardAuth → Authentik-binding (Don't Pass) | MAP-01, MAP-02 |
| F08 | IT | `admin.pixelpeak.test` → media01:8082 | HTTP/80 → 8082 | 🔐 `pp-it-admins` + TOTP | beheer-app: step-up MFA | Traefik forwardAuth → binding → flow `pp-admin-authorization` (TOTP) | IAM-01, SEC-02 |
| F09 | Staff / IT / Guest | media01:8096, :8081, :8082, :9000 **rechtstreeks** | TCP | ⛔ | backends alleen via Traefik (anders geen auth, headers of logging) | `DOCKER-USER` media01 (bron ≠ .191 → drop); de Tailscale-policy heeft geen grant naar `tag:media` voor members | PRX-02, PRX-03, WEB-02 |
| F10 | iedereen behalve edge01 | game01:8083 rechtstreeks | TCP | ⛔ | kaartbackend alleen via forward auth | `DOCKER-USER` → chain `PP-GAME01` (LOG + DROP); policytest `deny tag:game:8083` | MAP-03 |
| F11 | edge01 (Traefik) | media01:8096/8081/8082/9000, game01:8083 | TCP over het labnetwerk | ✅ | de enige toegelaten weg naar de backends | `DOCKER-USER`-uitzondering voor bron 10.20.27.191 | PRX-01, MAP-03 |
| F12 | Authentik server/worker | PostgreSQL | TCP/5432 (Docker-intern) | ✅ | de IdP heeft zijn database nodig | Docker-netwerk `authentik-db` met `internal: true`, alleen server + worker | PRX-03 |
| F13 | alle andere containers + alle hosts | PostgreSQL | TCP/5432 | ⛔ | alleen Authentik bereikt de DB | geen `ports:` op postgresql; ander Docker-netwerk | PRX-03 |
| F14 | labclient | game01 Minecraft | TCP/25565 (`10.20.27.193`) | ✅ (+ whitelist) | §6.11: lokaal rechtstreeks | gepubliceerde Docker-poort; `online-mode` + whitelist | MC-01 (lab), MC-02 |
| F15 | tailnetlid **in** `group:minecraft` | game01 Minecraft | TCP/25565 (`100.84.147.116`) | ✅ (+ whitelist) | externe playtesters | Tailscale-grant `group:minecraft` → `tag:game` tcp:25565; whitelist | VPN-02, MC-01 |
| F16 | tailnetlid **niet** in `group:minecraft` (ook IT) | game01 Minecraft | TCP/25565 via Tailscale | ⛔ | tailnet ≠ alle poorten | Tailscale (deny by omission) | VPN-03, MC-02 |
| F17 | iedereen | game01 RCON | TCP/25575 | ⛔ | RCON uit, geen beheerkanaal | `ENABLE_RCON=FALSE`, niet gepubliceerd, er luistert niets; policytest deny | MC-02 |
| F18 | IT (`group:it-admins`) | SSH op alle VM's | TCP/22 | ✅ | beheer | Tailscale-grant tcp:22; `pp_host` (lab + `tailscale0`); sshd `AllowUsers student` | MGT-01 |
| F19 | Staff / playtester | SSH op alle VM's | TCP/22 via Tailscale | ⛔ | Staff bereikt geen beheer | Tailscale (geen grant) | SEC-02, VPN-04 |
| F20 | iedereen via het netwerk | Traefik-dashboard | TCP/8090 | ⛔ | management niet onbeveiligd bereikbaar | entrypoint alleen op `127.0.0.1`; `pp_host` | PRX-03, SEC-02 |
| F21 | IT | Traefik-dashboard | SSH-tunnel → 127.0.0.1:8090 | ✅ | IT-beheer | SSH-authenticatie (F18) | PRX-03 |
| F22 | niet-admin (Authentik) | `/if/admin/` (Authentik-beheer) | HTTP | ⛔ | beheer alleen voor IT | Authentik (geen superuser → doorgestuurd naar de gebruikersinterface) | SEC-02 |
| F23 | server ↔ server via Tailscale (bv. edge01 → media01) | elke poort | – | ⛔ | een gecompromitteerde node mag niet lateraal bewegen via het tailnet | Tailscale: geen grant tussen tags (en wederzijds onzichtbaar) | (zichtbaarheidstabel, [tailscale-policy.md](../access/tailscale-policy.md)) |
| F24 | Jellyfin-container | `auth.pixelpeak.test` (via edge01:80) | HTTP | ✅ | OIDC-code-uitwisseling server-naar-server, dezelfde issuer als de browser | `extra_hosts` → 10.20.27.191; Traefik-route `auth` | JEL-01 |
| F25 | elke VM | alles wat niet hierboven staat | – | ⛔ | default deny | `pp_host` `policy drop` + begrensde LOG `pp-drop` | (bv. TCP/8000-test, werklog 2026-12-02) |

**Telling:** 25 stromen, waarvan 10 positief (✅ of 🔐) en 15 negatief (⛔). Elke stroom heeft een test-ID of een verwijzing naar bewijs.

---

## 3. Minimale policy uit §6.3: waar staat het bewijs?

| Eis | Stromen | Bewijs |
|---|---|---|
| Guest bereikt geen interne of managementzone | F01 | SEC-01 |
| Staff bereikt geen managementinterfaces | F19, F20, F22, F08 | SEC-02 |
| DMZ/edge bereikt alleen de noodzakelijke backendpoorten | F11 (alleen 8096/8081/8082/9000/8083); edge01 en media01 zien elkaar niet in het tailnet (F23) | PRX-01, `DOCKER-USER` |
| alleen Traefik op edge01 bereikt de webbackends | F09, F10, F11 | PRX-02, PRX-03, MAP-03 |
| kaartbackend aanvaardt alleen edge01 | F10 | MAP-03 |
| alleen Authentik bereikt PostgreSQL | F12, F13 | PRX-03 (`ss`, `docker network inspect`) |
| Jellyfin niet rechtstreeks via 8096 | F09 | PRX-02 |
| Minecraft lokaal + extern via Tailscale | F14, F15 | MC-01, VPN-02 |
| RCON uit, 25575 dicht | F17 | MC-02 |
| tailnet ≠ alle nodes of poorten | F16, F19, F23 | VPN-03, SEC-02, de zichtbaarheidstabel |
| deny by omission | F25 + Tailscale zonder `*`-regel | TCP/8000-test, policytests |

---

## 4. Defense in depth per verkeerstype

```mermaid
flowchart TB
    subgraph WEB["Webverkeer (bv. de kaart)"]
        direction TB
        w1["1. Tailscale-policy<br/>of het labnetwerk"] --> w2["2. pp_host<br/>(80 open)"] --> w3["3. Traefik<br/>Host-regel, headers"] --> w4["4. forwardAuth / OIDC<br/>Authentik-groep"] --> w5["5. DOCKER-USER<br/>alleen .191"] --> w6["6. backend"]
    end
    subgraph MC["Minecraft"]
        direction TB
        m1["1. Tailscale-policy<br/>(alleen group:minecraft)<br/>— niet op het labpad"] --> m2["2. Docker-poort 25565"] --> m3["3. online-mode<br/>(Mojang-account)"] --> m4["4. whitelist"]
    end
    subgraph SSH["Beheer (SSH)"]
        direction TB
        s1["1. Tailscale-policy<br/>(group:it-admins)"] --> s2["2. pp_host<br/>(lab + tailscale0)"] --> s3["3. sshd<br/>AllowUsers, MaxAuthTries,<br/>geen root"]
    end
```

**Waarom dit belangrijk is:** elke laag weigert ook als een andere laag faalt. Voorbeelden:
- Vergeet iemand de Authentik-binding op Jellyfin, dan weigert het plugin nog via **Roles**.
- Bereikt een labgebruiker 25565 zonder Tailscale, dan houdt de **whitelist** hem tegen.
- Stuurt iemand een valse identity-header, dan is de backend toch niet rechtstreeks bereikbaar.

---

## 5. Docker-poorten en de host-firewall (belangrijk inzicht)

| Publicatiemethode | Pad van het pakket | Ziet `pp_host` (input) het? | Afscherming | Voorbeelden |
|---|---|---|---|---|
| `ports:` (Docker-DNAT) | PREROUTING → **FORWARD** → container | **nee** | `DOCKER-USER` (match op `--ctorigdst`/`--ctorigdstport`) | Jellyfin, join, adminapp, Authentik, kaart, Minecraft |
| `network_mode: host` | rechtstreeks → **INPUT** | **ja** | `pp_host` | Traefik, CoreDNS (edge01) |

Daarom bestaan er **twee** firewallmechanismen. Op game01 bewijst het LOG-bericht `DST=172.18.0.3 DPT=8080` (het containeradres) dat de DNAT al gebeurd is vóór de FORWARD-chain.
