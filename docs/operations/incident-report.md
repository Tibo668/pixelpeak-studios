# Incidentrapport (§6.12)

> Dit document bevat **het verplichte incidentrapport** (§A: een geheim in de logs, onderzocht over meerdere lagen) en een **tweede, korter incident** (§B: een storing van de IdP) dat de methodische troubleshooting en het fail-closed gedrag in de praktijk toont.
> **Geen secrets:** het gelekte token en de wachtwoorden worden nergens herhaald (§10). Tellingen zijn gemaakt met `grep -c`, zodat het token zelf nooit opnieuw op het scherm kwam.

---

## A. Jellyfin-sessietoken in de URL, een screenshot en de access log van Traefik (2026-12-03)

### A.1 Symptoom en impact

| | |
|---|---|
| **Ontdekt** | 2026-12-03, tijdens de WebSocket-test van de Jellyfin-route (Tibo) |
| **Symptoom** | het browserscreenshot (F12 → Network → WS) toonde `ws://jellyfin.pixelpeak.test/socket?api_key=<token>&deviceId=…`. Het screenshot was al gedeeld in een chatgesprek |
| **Wat is `api_key`?** | het **sessietoken** van Jellyfin. Wie het heeft, kan zonder wachtwoord als die gebruiker handelen, tot het token ingetrokken wordt |
| **Impact** | vertrouwelijkheid: een geldig sessietoken stond (1) in een gedeeld screenshot en (2) in **5 regels** van de access log van Traefik op edge01 |
| **Ernst** | middel: een labo-account zonder adminrechten op de media, maar het principe (geheimen in logs) is ernstig |

### A.2 Verwachte werking

- De access log van Traefik bewaart **geen gevoelige gegevens**. Het ontwerp had `fields.headers.defaultMode: drop`, dus geen cookies of Authorization-headers.
- Geheimen horen niet in screenshots of chats (§10).

### A.3 Hypothesen (in logische volgorde) en controles

| # | Hypothese | Controle | Resultaat |
|---|---|---|---|
| H1 | het token staat **alleen** in het screenshot (de client) | is het ook server-side terug te vinden? | → H2 |
| H2 | Traefik logt de volledige URL, inclusief de query | `sudo docker compose logs traefik 2>&1 \| grep -c 'api_key='` | **5** → bevestigd |
| H3 | `headers.defaultMode: drop` had dit moeten tegenhouden | de documentatie + de config nalezen | **fout uitgangspunt:** die optie geldt alleen voor **headers**, en alleen in JSON-formaat. De log stond nog in het standaard-**CLF**-formaat, met de volledige request-URI |
| H4 | het token staat ook in de logs van de backend of de browser | Jellyfin-logs / de browsergeschiedenis | buiten Traefik niet verder verspreid; het token wordt toch ingetrokken (A.5), dus overal ongeldig |

```mermaid
flowchart LR
    B["Browser<br/>WebSocket-URL met api_key"] -->|"HTTP GET /socket?api_key=…"| T["Traefik (edge01)<br/>CLF-access-log = volledige URI"]
    T --> L[("access log<br/>5 regels met token")]
    T --> J["Jellyfin (media01)"]
    B -.->|"screenshot"| C["gedeeld chatgesprek"]
```

### A.4 Gebruikte commando's, logs en events

```bash
# telling zonder het token te tonen
sudo docker compose logs traefik 2>&1 | grep -c 'api_key='        # → 5
# na de fix
sudo docker compose up -d --force-recreate traefik                  # nieuwe container = nieuw logbestand
sudo docker compose logs traefik 2>&1 | grep -c 'api_key='        # → 0
sudo docker compose logs traefik 2>&1 | grep -c '"RequestPath"'    # → 0
```

### A.5 Root cause

Twee oorzaken samen:
1. **Applicatiegedrag:** Jellyfin zet zijn sessietoken in de **querystring** van de WebSocket-URL. Een WebSocket in de browser kan geen eigen headers zetten.
2. **Logconfiguratie:** de access log van Traefik stond in het **CLF**-formaat. Dat schrijft altijd de volledige URI weg. De ontwerpaanname ("headers droppen volstaat") dekte de query niet, en ze was niet geverifieerd met een echte gevoelige aanvraag.

### A.6 Oplossing (volgorde: intrekken → oorzaak weg → kopieën opruimen → documenteren)

| Stap | Actie | Waarom deze volgorde |
|---|---|---|
| 1. **intrekken** | uitgelogd in Jellyfin → het token is ongeldig (de volgende login gaf een nieuw token). Extra, aan de teammate gevraagd: het toestel verwijderen in Dashboard → Devices (zie A.9) | een gelekt geheim eerst onbruikbaar maken |
| 2. **oorzaak weg** | `traefik.yml`: `accessLog.format: json`, `fields.names.RequestPath: drop`, `fields.headers.defaultMode: drop` | anders lekt de volgende sessie opnieuw |
| 3. **kopieën opruimen** | `docker compose up -d --force-recreate traefik`: de oude container + zijn logbestand zijn weg | de bestaande 5 regels verwijderen |
| 4. **screenshot** | niet gebruikt in het dossier, tenzij het token volledig onleesbaar gemaakt is | §10 |
| 5. **documenteren** | de werklog + dit rapport, **zonder** het token | – |

```yaml
accessLog:
  format: json
  fields:
    defaultMode: keep
    names:
      RequestPath: drop      # pad + query niet loggen (tokens in de URL)
    headers:
      defaultMode: drop      # geen cookies / Authorization
```

### A.7 Postchecks

| Controle | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `grep -c 'api_key='` na het opnieuw aanmaken **en een nieuwe Jellyfin-sessie met WebSocket** | 0 | 0 | PASS |
| `grep -c '"RequestPath"'` | 0 | 0 | PASS |
| de log blijft bruikbaar voor troubleshooting | `RouterName`, `ServiceName`, `entryPointName`, `ClientHost`, `RequestHost`, `DownstreamStatus` aanwezig | `"RouterName":"jellyfin@file"`, `"entryPointName":"web-ts"`, … | PASS |
| het oude token werkt niet meer | uitgelogd → een nieuwe login geeft een nieuw token | bevestigd | PASS |

### A.8 Preventieve maatregel

- De access log logt **nooit** paden of queries. Routerings- en statusvelden volstaan voor troubleshooting (§6.5); het exacte pad staat nog in de backendlog.
- **Een logconfiguratie verifiëren met een echte gevoelige aanvraag**, niet alleen aannemen dat ze werkt.
- Screenshots van DevTools vóór het delen nakijken op tokens (`api_key`, `code=`, `state=`, `itoken`).

### A.9 Preventieve opvolging

| Actie | Eigenaar | Status |
|---|---|---|
| de regel "geen tokens in screenshots/chats" in de werkafspraken | team | ✅ (werklog) |
| bij latere OIDC-tests ook `code=` en `state=` redigeren | Tibo | ✅ toegepast (2026-12-08) |
| het Jellyfin-toestel van de oude sessie verwijderen (Dashboard → Devices) | teammate | ⏳ te bevestigen |
| een periodieke controle `grep -c 'api_key='` op de Traefik-log (bv. in een toekomstig statusscript) | team | voorstel (bonus/monitoring) |
| productie: TLS zodat URL's niet in klare tekst over het netwerk gaan | – | R-06 |

---

## B. Authentik "live" maar niet "ready" na het roteren van het DB-wachtwoord (2026-12-10)

### B.1 Symptoom en impact

| | |
|---|---|
| **Wanneer** | 2026-12-10, vlak na de FAIL-01-test |
| **Symptoom** | na het verwijderen van de testblokkade `pp-failtest` bleven `map.` en `auth.` **503** geven (verwacht: 302) |
| **Impact** | geen enkele Authentik-beschermde route was bruikbaar: geen nieuwe logins, geen kaart, geen admin. `join.` bleef werken. **Geen datalek**: alles faalde gesloten |

### B.2 Verwachte werking

Na `sudo nft delete table inet pp-failtest` hoort de normale toestand meteen terug te keren. Op 2026-12-08 lukte dat zonder herstart (302).

### B.3 Hypothesen (laag per laag, van de client naar de database)

```mermaid
flowchart TD
    S["map./auth. → 503"] --> H1{"H1: testblokkade nog actief?<br/>nft list tables"}
    H1 -- "nee, pp-failtest weg" --> H2{"H2: netwerk edge01 → media01:9000?<br/>curl /-/health/live/"}
    H2 -- "200: proces leeft" --> H3{"H3: Traefik zelf stuk?<br/>curl join via Traefik"}
    H3 -- "200: Traefik OK" --> H4{"H4: outpost rechtstreeks?<br/>curl :9000/outpost…/auth/traefik"}
    H4 -- "503: probleem IN Authentik" --> H5{"H5: Authentik ready?<br/>curl /-/health/ready/"}
    H5 -- "503: live ≠ ready → DB/Redis?" --> H6{"H6: logs media01<br/>docker logs authentik-server"}
    H6 --> RC["FATAL: password authentication failed<br/>for user 'authentik'"]
```

| # | Waar | Commando / bron | Resultaat | Conclusie |
|---|---|---|---|---|
| 1 | edge01 | `sudo nft list tables` | `pp-failtest` is weg | onze test is niet de oorzaak |
| 2 | edge01 | `curl http://10.20.27.192:9000/-/health/live/` | 200 | netwerk OK, het proces leeft |
| 3 | edge01 | `curl -H 'Host: join.pixelpeak.test' http://10.20.27.191/` | 200 | Traefik werkt |
| 4 | edge01 | `curl …:9000/outpost.goauthentik.io/auth/traefik` | **503** | het probleem zit in Authentik |
| 5 | edge01 | `sudo docker logs traefik` | 18:16:41Z `context deadline exceeded` (**vóór** de test) | de storing begon al vóór FAIL-01 |
| 6 | edge01 | `curl …/-/health/ready/` | **503** | "live" maar niet "ready": typisch DB/Redis |
| 7 | media01 | `docker logs authentik-server` | `FATAL: password authentication failed for user "authentik"`, de worker herstart steeds | **root cause** |

### B.4 Root cause

- De teammate roteerde het PostgreSQL-wachtwoord (opvolging van secrets die eerder in een chat gedeeld waren). Het nieuwe wachtwoord stond in `/srv/pixelpeak/authentik/.env`, maar **niet in de database**.
- `POSTGRES_PASSWORD` in Compose wordt alleen gebruikt bij de **eerste initialisatie** van een leeg datavolume. Een herstart of herbouw van de container wijzigt het wachtwoord in een bestaande database niet.

### B.5 Oplossing (door de teammate)

1. `docker exec -it <postgres-container> psql -U authentik -d authentik` → `\password authentik`. Interactief, zodat het wachtwoord niet in de shellgeschiedenis of de proceslijst komt.
2. Authentik herstart.

### B.6 Postchecks

| Controle | Verwacht | Werkelijk |
|---|---|---|
| `map.pixelpeak.test` (anoniem) | 302 | 302 |
| `auth.pixelpeak.test` | 302 | 302 |

### B.7 Preventieve maatregel en opvolging

| Les / maatregel | Eigenaar | Status |
|---|---|---|
| **De volgorde bij het roteren van een DB-wachtwoord:** (1) `\password` in de DB → (2) `.env` → (3) de app herstarten → (4) `ready` controleren. Toegevoegd aan het [runbook](installation-runbook.md) | team | ✅ gedocumenteerd |
| **live ≠ ready:** de Traefik-healthcheck van `auth` naar `/-/health/ready/` zetten | Tibo | ⏳ voorstel (R-10) |
| **wijzigingen aankondigen** op de gedeelde omgeving; niet tegelijk testen en wijzigen op dezelfde component | team | ✅ afspraak |
| alle gedeelde secrets roteren (Authentik secret key, PG) vóór de indiening | teammate | ✅ 2026-12-10: PG-wachtwoord en `AUTHENTIK_SECRET_KEY` geroteerd, `.env` op 600 |

**Positief:** de storing bevestigde onbedoeld FAIL-01 in een echte situatie. Geen enkele beschermde route gaf toegang zonder een werkende IdP.

---

## C. Andere technisch relevante problemen (kort, voor het procesdossier)

| Datum | Probleem | Oorzaak | Oplossing | Les |
|---|---|---|---|---|
| 2026-12-02 | Docker-regels weg na `systemctl restart nftables` | Debian `ExecStop=flush ruleset` | systemd-drop-in: `ExecStop=nft delete table inet pp_host` | een standaardconfiguratie raakt andere componenten |
| 2026-12-02 | echte drops niet gelogd | broadcastruis vrat de log-limiet op | `meta pkttype {broadcast,multicast} drop` vóór de log | bewijs zonder ruis |
| 2026-12-03 | join gaf `Connection refused` | mapping `8081:8080`, terwijl nginx op 80 luistert | mapping + healthcheck naar `:80` | een open poort ≠ een werkende app |
| 2026-12-03 | DNS: SERVFAIL, daarna alles NXDOMAIN | `hosts`-plugin zonder SOA; vaste pluginvolgorde | zonebestanden + de `file`-plugin | aannames verifiëren, regressietests |
| 2026-12-03 | een dubbele sleutel in `compose.yml` | een niet-idempotente `sed`, twee keer uitgevoerd | duplicaten verwijderd na `grep -n` | idempotent werken, `docker compose config` |
| 2026-12-03 | 1 vCPU in plaats van 2 | de cores van de basis-VM mee gekloond | Cores = 2 + een koude start | in de VM zelf controleren |
| 2026-12-08 | outpost stuurde de browser naar `10.20.27.192:9000` | `authentik_host` = het backend-IP | `http://auth.pixelpeak.test` | redirects moeten via Traefik |
| 2026-12-08 | Jellyfin-SSO bleef hangen op "Logging in…" | `X-Frame-Options: DENY` blokkeerde de iframe van het plugin | een eigen middleware met `SAMEORIGIN` voor de Jellyfin-route | headers per route beoordelen |
| 2026-12-08 | het BlueMap-logo zichtbaar voor een geweigerde gebruiker | de browsercache | tests met de cache uit | een vals positief uitsluiten |
