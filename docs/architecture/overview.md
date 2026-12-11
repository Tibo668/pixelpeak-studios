# Architectuuroverzicht – PixelPeak Studios

> **Voor wie:** een nieuwe lezer, de docent, en het team ter voorbereiding van de verdediging.
> **Kernvraag van de opdracht:** hoe bied je verschillende diensten gebruiksvriendelijk aan, zonder te veronderstellen dat VPN-toegang, een reverse proxy of een geslaagde login automatisch alles veilig maakt?
> **Ons antwoord in één zin:** het **netwerk** (Tailscale + firewall) beslist *of je een dienst kunt bereiken*, en **Authentik** of de **whitelist** beslist *of je ze mag gebruiken*. Elke laag weigert op zich.

---

## 1. Het grote plaatje

```mermaid
flowchart TD
    LAB(["labgebruiker<br/>10.20.0.0/16 of school-VPN"]):::user
    TSU(["thuiswerker / playtester<br/>Tailscale-client"]):::user

    subgraph EDGE["edge01 · 10.20.27.191 · DMZ/edge"]
        DNS["CoreDNS :53<br/>split-horizon DNS"]
        TRF["Traefik :80<br/>enige webingang"]
    end

    subgraph MEDIA["media01 · 10.20.27.192 · media services"]
        JF["Jellyfin :8096<br/>login via OIDC"]
        AK["Authentik :9000<br/>+ PostgreSQL + Redis"]
        ADM["adminapp :8082<br/>forward auth + TOTP"]
        JOIN["uitnodigingspagina :8081<br/>publiek"]
    end

    subgraph GAME["game01 · 10.20.27.193 · game"]
        MC["Minecraft :25565<br/>whitelist"]
        MAP["wereldkaart :8083<br/>forward auth"]
    end

    LAB -->|"53 + 80"| EDGE
    TSU ==>|"Tailscale: 53 + 80"| EDGE
    LAB -->|"25565"| MC
    TSU ==>|"Tailscale: 25565<br/>alleen group:minecraft"| MC
    TRF -->|"alleen vanaf edge01"| MEDIA
    TRF -->|"alleen vanaf edge01"| MAP

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

**Lezen:** dunne pijl = via het labnetwerk · dikke pijl = via Tailscale · de backends op media01 en game01 aanvaarden webverkeer alleen van edge01.

| VM | Rol (zone) | Belangrijkste componenten | vCPU / RAM / disk |
|---|---|---|---|
| `edge01` | DMZ/edge: het enige webtoegangspunt | Traefik, CoreDNS, nftables, Tailscale | 1 / 1,5 GiB / 10 GiB |
| `media01` | media services + identity | Jellyfin, Authentik (server, worker, PostgreSQL, Redis), adminapp, uitnodigingspagina | 2 / 5,5 GiB / 28 GiB |
| `game01` | game | Minecraft (vanilla), BlueMap-kaart (statisch, nginx) | 2 / 3,5 GiB / 12 GiB |

Details: [vm-inventory.md](../../proxmox/vm-inventory.md) · [ip-plan.md](../network/ip-plan.md) · [resource-budget.md](resource-budget.md).

**Belangrijke ontwerpprincipes:**

| Principe | Hoe toegepast |
|---|---|
| één webtoegangspunt | alle webdiensten via Traefik op edge01. Backends zijn alleen bereikbaar vanaf 10.20.27.191 (`DOCKER-USER`) |
| twee ingangen, dezelfde routes | entrypoint `web-lab` (10.20.27.191:80) en `web-ts` (100.79.247.2:80) bieden exact dezelfde routers aan |
| identity-aware access | Authentik beslist per groep: OIDC voor Jellyfin, forward auth voor de kaart en de adminapp |
| least privilege in het netwerk | Tailscale: iedereen mag naar edge01:80/53, alleen `group:minecraft` naar 25565, alleen `group:it-admins` naar 22. Geen subnetrouter, geen `*`-regel |
| deny by omission | nftables `policy drop`, Tailscale zonder catch-all, Traefik geeft 404 bij een onbekende host |
| fail closed | valt Authentik weg, dan geven de kaart, admin en een nieuwe Jellyfin-login 5xx. Alleen `join` blijft werken |
| reproduceerbaar | alles via Docker Compose, vaste image-tags, config in Git, secrets in `.env` (niet in Git) |

---

## 2. De vijf toegangspatronen (§3)

### Hoe lees je deze figuren?

Elke figuur leest van **boven naar onder**: één request, van de gebruiker tot de dienst.

| Vorm / kleur | Betekenis |
|---|---|
| 🔵 afgerond blok | wie de request start |
| ⬜ rechthoek | een component (VM + poort) |
| 🟡 ruit | een **controle**: hier wordt beslist |
| 🟥 rood blok | **geweigerd**, met de test die het bewijst |
| 🟩 groen blok | **toegelaten**, met de test die het bewijst |

De nummers ①②③ op de pijlen verwijzen naar de stappentabel onder de figuur.

### 2.1 Jellyfin: VPN → reverse proxy → centrale identiteit (OIDC)

```mermaid
flowchart TD
    U(["medewerker test-media<br/>tailnet of lab"]):::user
    TS{"Tailscale-policy<br/>tcp:80 naar tag:edge?"}:::check
    T["Traefik op edge01<br/>router jellyfin"]
    J["Jellyfin + SSO-plugin<br/>media01:8096"]
    A{"Authentik<br/>wachtwoord juist én<br/>lid van pp-media-users?"}:::check
    C["Jellyfin wisselt de code<br/>in voor een ID-token"]
    X1["⛔ geen verbinding"]:::deny
    X2["⛔ Toestemming geweigerd<br/>JEL-02"]:::deny
    OK["✅ bibliotheek PixelPeak Test Media<br/>JEL-01, VPN-01"]:::ok

    U -->|"① via tailnet"| TS
    U -->|"① via lab: geen Tailscale-stap"| T
    TS -->|"nee"| X1
    TS -->|"ja: autogroup:member"| T
    T -->|"② alleen edge01 mag naar :8096"| J
    J -->|"③ doorsturen naar de login"| A
    A -->|"nee"| X2
    A -->|"④ ja: code terug naar Jellyfin"| C
    C -->|"⑤ groups-claim bevat pp-media-users"| OK

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef check fill:#fff3cd,stroke:#e0a800,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

| Stap | Wat gebeurt er | Waar |
|---|---|---|
| ① | `jellyfin.pixelpeak.test` wordt opgezocht. Via het tailnet antwoordt CoreDNS `100.79.247.2` (Split DNS), via het lab `10.20.27.191`. Op het tailnet laat de policy alleen tcp:80 en dns:53 naar `tag:edge` toe. | edge01 + Tailscale |
| ② | Traefik stuurt de request door naar `10.20.27.192:8096`. De firewall op media01 laat 8096 alleen toe vanaf edge01. | edge01 → media01 |
| ③ | De gebruiker opent `/sso/OID/start/authentik`. Jellyfin antwoordt met een redirect naar `auth.pixelpeak.test`. Ook die login loopt via Traefik. | media01 (Authentik :9000) |
| ④ | Authentik controleert het wachtwoord en de binding `pp-media-users`. Is alles goed, dan stuurt Authentik de browser terug met een eenmalige `code`. | Authentik |
| ⑤ | Jellyfin wisselt die code **server-naar-server** in voor een ID-token. Daarvoor wijst `extra_hosts` in de Jellyfin-container `auth.pixelpeak.test` naar `10.20.27.191`. Bevat de claim `groups` de groep `pp-media-users`, dan maakt Jellyfin een sessie aan. | media01 → edge01 → Authentik |

- **Jellyfin is nooit rechtstreeks bereikbaar op 8096** (PRX-02).
- Na de login loopt het afspelen via de WebSocket (`101 Switching Protocols`) en **direct play**.
- Detail: [reverse-proxy.md](../access/reverse-proxy.md) en [identity-access-matrix.md](../access/identity-access-matrix.md).

### 2.2 Minecraft: rechtstreeks, met een VPN-policy voor externen

```mermaid
flowchart TD
    P(["externe playtester<br/>tailnet"]):::user
    L(["labgebruiker<br/>10.20.0.0/16"]):::user
    TS{"Tailscale-policy<br/>lid van group:minecraft?"}:::check
    G["game01:25565<br/>Docker → Minecraft-container"]
    MJ{"Mojang<br/>gekocht account?"}:::check
    WL{"staat de UUID<br/>op de whitelist?"}:::check
    X1["⛔ geen verbinding<br/>VPN-03, MC-02"]:::deny
    X2["⛔ Failed to verify username"]:::deny
    X3["⛔ not whitelisted"]:::deny
    OK["✅ joined the game<br/>MC-01, VPN-02"]:::ok

    P -->|"① minecraft.pixelpeak.test"| TS
    TS -->|"nee"| X1
    TS -->|"② ja"| G
    L -->|"① rechtstreeks 10.20.27.193:25565"| G
    G -->|"③"| MJ
    MJ -->|"nee"| X2
    MJ -->|"ja: UUID"| WL
    WL -->|"nee"| X3
    WL -->|"④ ja"| OK

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef check fill:#fff3cd,stroke:#e0a800,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

| Stap | Wat gebeurt er | Waar |
|---|---|---|
| ① | Op het tailnet geeft CoreDNS `100.84.147.116`. Een labgebruiker verbindt rechtstreeks met het LAN-adres. | edge01 (DNS) |
| ② | Alleen `group:minecraft` heeft een grant naar `tag:game` tcp:25565. Wie niet in die groep zit, krijgt geen verbinding op 25565, ook een IT-beheerder niet. | Tailscale |
| ③ | Docker stuurt 25565 door naar de container. De server staat in `online-mode` en laat Mojang controleren of het een gekocht account is. | game01 |
| ④ | De server vergelijkt de UUID met de whitelist. Die komt uit `.env` (`MC_WHITELIST`) en wordt bij elke start gesynchroniseerd. | game01 |

- **Labpad:** er is geen Tailscale-stap. Daar is de **whitelist** de enige controle (§6.11 vraagt lokale toegang).
- **Minecraft gaat niet via Traefik** (geen HTTP) en **niet via Authentik**. Authentik-groepen geven dus geen Minecraft-toegang.
- **RCON staat uit** en 25575 is op geen enkel pad bereikbaar.

### 2.3 Adminpagina: identity-aware access (forward auth + groep + TOTP)

```mermaid
flowchart TD
    I(["IT-beheerder test-it"]):::user
    T["Traefik op edge01<br/>middleware forwardAuth"]
    S{"Authentik-outpost<br/>geldige sessiecookie?"}:::check
    L["Authentik-login<br/>gebruikersnaam + wachtwoord"]
    G{"lid van pp-it-admins?"}:::check
    M{"TOTP-code juist?"}:::check
    CB["callback zet de sessiecookie"]
    B["adminapp media01:8082<br/>alleen bereikbaar vanaf edge01"]
    X1["⛔ Toestemming geweigerd<br/>geen TOTP-vraag"]:::deny
    X2["⛔ code opnieuw vragen"]:::deny
    OK["✅ adminpagina toont<br/>test-it en pp-it-admins<br/>IAM-01"]:::ok

    I -->|"① admin.pixelpeak.test"| T
    T -->|"② vraag aan de outpost"| S
    S -->|"nee"| L
    L -->|"③"| G
    G -->|"nee"| X1
    G -->|"④ ja"| M
    M -->|"nee"| X2
    M -->|"ja"| CB
    CB -->|"⑤ opnieuw naar ①, nu met cookie"| T
    S -->|"⑥ ja: 200 + X-authentik-headers"| B
    B --> OK

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef check fill:#fff3cd,stroke:#e0a800,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

| Stap | Wat gebeurt er | Waar |
|---|---|---|
| ① | De browser vraagt `http://admin.pixelpeak.test/`. | edge01 |
| ② | Traefik stuurt **eerst** een controlevraag naar de outpost (`trustForwardHeader: false`). Zonder geldige cookie volgt een redirect naar de login. | edge01 → media01:9000 |
| ③ | Na het wachtwoord controleert de autorisatieflow `pp-admin-authorization` **eerst de groep**. Een niet-lid krijgt dus nooit een TOTP-vraag. | Authentik |
| ④ | Een lid moet een 6-cijferige TOTP-code geven. De eerste keer stelt de gebruiker de authenticator in via een QR-code. | Authentik |
| ⑤ | Authentik stuurt de browser naar `/outpost.goauthentik.io/callback`. Traefik geeft die route met priority 100 aan de outpost, die de sessiecookie zet. | edge01 → outpost |
| ⑥ | Met de cookie antwoordt de outpost `200` en de headers `X-authentik-username` en `X-authentik-groups`. Traefik **overschrijft** eventueel meegestuurde headers met die waarden en stuurt de request door naar de adminapp. | edge01 → media01:8082 |

- De adminapp heeft **zelf geen OIDC**. Ze vertrouwt de headers alleen omdat **alleen edge01** haar kan bereiken.
- Een zelf meegestuurde header `X-authentik-username: akadmin` helpt niet: zonder cookie volgt een redirect naar de login (IAM-02).
- Bij uitval van de outpost antwoordt Traefik **500** en wordt er niets doorgestuurd (FAIL-01).

### 2.4 Uitnodigingspagina: publieke front-end, afgeschermde backend

```mermaid
flowchart TD
    K(["kandidaat-playtester<br/>lab of tailnet, geen login"]):::user
    T["Traefik op edge01<br/>router join + security-headers<br/>geen forwardAuth"]
    N["nginx op media01:8081<br/>statische HTML/CSS"]
    P["✅ uitnodigingspagina<br/>WEB-01"]:::ok
    E{"Authentik pp-enrollment<br/>geldige persoonlijke<br/>uitnodiging?"}:::check
    X1["⛔ DOCKER-USER: drop<br/>WEB-02, PRX-03"]:::deny
    X2["⛔ Ongeldige uitnodiging<br/>IAM-04"]:::deny
    OK["✅ account in pp-pending-players<br/>nog geen enkele dienst<br/>IAM-03, IAM-05"]:::ok

    K -->|"① join.pixelpeak.test"| T
    K -.->|"rechtstreeks naar :8081"| X1
    T -->|"② alleen edge01 mag naar :8081"| N
    N --> P
    P -->|"③ knop: ik heb een uitnodiging"| E
    E -->|"nee"| X2
    E -->|"④ ja"| OK

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef check fill:#fff3cd,stroke:#e0a800,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

| Stap | Wat gebeurt er | Waar |
|---|---|---|
| ① | Iedereen in het labbereik of op het tailnet opent de pagina zonder login. | edge01 |
| ② | Traefik haalt de pagina bij nginx op media01. Een rechtstreekse verbinding met :8081 wordt in DOCKER-USER gedropt (stippellijn). | edge01 → media01 |
| ③ | De pagina bevat alleen uitleg en een knop naar de enrollmentflow. Er is geen formulier en er staat geen uitnodiging op. | browser |
| ④ | Authentik maakt alleen een account aan met een geldige, niet-verbruikte uitnodiging. Het nieuwe account komt in `pp-pending-players` en heeft nog geen toegang tot een dienst. Een beheerder keurt het later goed (zie [enrollment-lifecycle.md](../access/enrollment-lifecycle.md)). | Authentik |

- **De route is publiek, de backend niet.** Iedereen in het labbereik of het tailnet ziet de pagina zonder login. De nginx-poort zelf bereikt alleen edge01.
- Geen formulier, geen database, geen tokens. Registreren kan alleen met een **persoonlijke uitnodiging**, en die staat nooit op de pagina.
- De pagina blijft werken als Authentik uitvalt (FAIL-01: `join` → 200).

### 2.5 Wereldkaart: groepsgebonden toegang tot een backend op game01

```mermaid
flowchart TD
    V(["kaartgebruiker"]):::user
    T["Traefik op edge01<br/>middleware forwardAuth"]
    S{"Authentik-outpost<br/>ingelogd?"}:::check
    G{"lid van pp-map-viewers?"}:::check
    M["map-web op game01:8083<br/>alleen bereikbaar vanaf edge01"]
    X1["↪ redirect naar de login<br/>MAP-02a"]:::deny
    X2["⛔ Toestemming geweigerd<br/>MAP-02b, IAM-05"]:::deny
    X3["⛔ DOCKER-USER: drop<br/>MAP-03"]:::deny
    OK["✅ statische BlueMap-kaart<br/>MAP-01"]:::ok

    V -->|"① map.pixelpeak.test"| T
    V -.->|"rechtstreeks naar :8083"| X3
    T -->|"② vraag aan de outpost"| S
    S -->|"nee"| X1
    S -->|"ja"| G
    G -->|"nee"| X2
    G -->|"③ ja"| M
    M --> OK

    classDef user fill:#e7f1ff,stroke:#0d6efd,color:#000
    classDef check fill:#fff3cd,stroke:#e0a800,color:#000
    classDef deny fill:#f8d7da,stroke:#dc3545,color:#000
    classDef ok fill:#d4edda,stroke:#28a745,color:#000
```

| Stap | Wat gebeurt er | Waar |
|---|---|---|
| ① | De browser vraagt `http://map.pixelpeak.test/`. | edge01 |
| ② | Hetzelfde forward-auth-mechanisme als bij de adminpagina, maar met de binding `pp-map-viewers` en zonder TOTP. | edge01 → media01:9000 |
| ③ | Traefik stuurt de request over het labnetwerk naar `10.20.27.193:8083`. DOCKER-USER op game01 laat alleen edge01 (.191) toe. | edge01 → game01 |

- De kaart draait **op game01, niet op edge01**: Traefik routeert veilig naar een backend op een andere VM.
- BlueMap heeft de kaart **eenmalig** gerenderd (Minecraft tijdelijk gestopt, de renderer begrensd op 1 vCPU / 1 GB). nginx serveert ze daarna alleen-lezen (16 MB, limiet 256 MB RAM).

---

## 3. Netwerktoegang vs. applicatietoegang

| Situatie | Netwerk (Tailscale/firewall) | Applicatie (Authentik/whitelist) | Resultaat |
|---|---|---|---|
| playtester → Jellyfin | ✅ edge01:80 | ⛔ geen `pp-media-users` | geweigerd door Authentik (VPN-04) |
| playtester → SSH | ⛔ geen grant tcp:22 | – | geweigerd door Tailscale (SEC-02) |
| IT-beheerder → Minecraft via Tailscale | ⛔ niet in `group:minecraft` | (whitelist OK) | geweigerd door Tailscale (MC-02) |
| dezelfde IT-beheerder → Minecraft via het lab | ✅ labpad | ✅ whitelist | toegelaten: een ander pad, andere lagen |
| pending account → kaart | ✅ edge01:80 | ⛔ geen `pp-map-viewers` | geweigerd (IAM-05) |
| valse header `X-authentik-username: akadmin` | ✅ edge01:80 | ⛔ geen sessiecookie | 302 naar de login (IAM-02) |

---

## 4. Wat gebeurt er bij uitval?

| Component valt uit | Effect | Waarom zo |
|---|---|---|
| Authentik / outpost | kaart, admin → 500; nieuwe Jellyfin-login → 500; `auth.` → 503; **join → 200**; een bestaande Jellyfin-sessie blijft werken | fail closed: vertrouwelijkheid boven beschikbaarheid |
| Traefik (edge01) | alle webdiensten weg; Minecraft werkt verder | single point of failure (risico R-11) |
| Tailscale (coördinatieserver of client) | externe gebruikers verliezen de toegang; labgebruikers werken verder via `web-lab` | risico R-13 |
| PostgreSQL | Authentik "live" maar niet "ready" → zoals uitval van Authentik | zie [incident-report.md](../operations/incident-report.md) §B |
| game01 | Minecraft + kaart weg; webdiensten op media01 werken verder | VM-scheiding |

---

## 5. Verder lezen

| Thema | Document |
|---|---|
| zones + toegangsmatrix | [zones-access-matrix.md](../network/zones-access-matrix.md) |
| Tailscale, Split DNS, padanalyse, zichtbaarheid | [tailscale-policy.md](../access/tailscale-policy.md) |
| Traefik, routes, headers, logging | [reverse-proxy.md](../access/reverse-proxy.md) |
| groepen en rechten per dienst | [identity-access-matrix.md](../access/identity-access-matrix.md) |
| uitnodiging → pending → goedgekeurd → gedeactiveerd | [enrollment-lifecycle.md](../access/enrollment-lifecycle.md) |
| ontwerpbeslissingen | [decisions/](decisions/) |
| tests | [acceptance-tests.md](../testing/acceptance-tests.md) |
