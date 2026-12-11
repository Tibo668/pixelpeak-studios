# Acceptatietests (§7) – centrale testmatrix

> **Doel:** één overzicht van alle 28 verplichte tests. Per test staan de context, de uitvoering en het bewijs.
> **Ruwe bron:** [`docs/process/werklog.md`](../process/werklog.md). Elke test verwijst naar de datum van de sectie in de werklog.
> **Geen secrets (§10):** wachtwoorden, uitnodigingslinks, TOTP-codes en -QR's, tokens en `code=`/`state=`-waarden zijn weggelaten of vervangen door `<...>`. E-mailadressen staan als `<beheerder>@github`, `<playtester>@gmail.com` en `<teammate>@gmail.com`, de Minecraft-speler als `<speler>`. Het publieke IP van de school staat als `<publiek-IP-school>`.

---

## 1. Hoe lees je deze matrix?

| Kolom | Betekenis |
|---|---|
| **ID** | test-ID uit §7 van de opdracht |
| **Datum / uitvoerder** | wanneer en door wie |
| **Precondities / identiteit** | toestand vóór de test + met welk account of toestel |
| **Actie** | het concrete commando of de handeling |
| **Verwacht / werkelijk** | wat moest gebeuren en wat er echt gebeurde |
| **Status** | `PASS`, `FAIL` of `BLOCKED` (+ `OPEN` voor een nog niet uitgevoerd deel) |
| **Bewijs** | beknopte, geredigeerde output |
| **Enforcement point** | welke laag de beslissing nam |

### 1.1 Testidentiteiten en testtoestellen

Eén student moet vaak meerdere rollen simuleren (§6.4). Daarom gebruiken we **gescheiden identiteiten per laag**.

**Tailscale (netwerkidentiteit)**

| Identiteit | Tailscale-groep | Toestel / profiel | Tailscale-IP | Gebruikt voor |
|---|---|---|---|---|
| `<beheerder>@github` | `group:it-admins` | beheerderslaptop, profiel `aa03` | 100.94.52.111 | IT, SSH, negatieve Minecraft-test |
| `<playtester>@gmail.com` | `group:minecraft` | dezelfde laptop, profiel `4dcc` (`laptop-van-tibo-1`) | 100.123.214.111 | playtester, Guest/Staff-limieten |
| `<teammate>@gmail.com` | `group:it-admins` | laptop van de teammate | – | tweede beheerder, VPN-03 (policy) |

Wisselen gebeurt met `tailscale switch <profiel>`. Elk profiel is in het tailnet een **apart toestel met een eigen eigenaar**. De bron-IP in de serverlogs toont dus welk profiel actief was.

**Authentik (applicatie-identiteit)**

| Account | Groep(en) | Bewijst |
|---|---|---|
| `test-pending` | `pp-pending-players` | pending = geen rechten (IAM-05) |
| `test-playtester` | `pp-playtesters` | playtester ≠ Jellyfin/kaart/beheer (JEL-02, VPN-04, SEC-02) |
| `test-media` | `pp-media-users` | Jellyfin toegelaten, kaart en admin geweigerd |
| `test-map` | `pp-map-viewers` | kaart toegelaten, Jellyfin geweigerd |
| `test-it` | `pp-it-admins` | adminapp + TOTP |
| `kanidaat-test-02` | (via uitnodiging) pending → `pp-map-viewers` → gedeactiveerd | lifecycle (IAM-03/06, MAP-01) |

**Minecraft (spelidentiteit):** één gekocht Java-account `<speler>`, op de whitelist via `.env` (niet in Git).

**Browserregel bij elke weigeringstest:** alle privévensters sluiten, een nieuw privévenster openen, F12 → *Disable cache*. Waarom: Chromium-privévensters delen onderling cookies en cache. Op 2026-12-08 toonde een gecachte `index.html` bijna een vals positief resultaat; zie MAP-02.

---

## 2. Samenvatting

| ID | Type | Kort | Datum | Uitvoerder | Status |
|---|---|---|---|---|---|
| PVE-01 | resource | 3 VM's binnen het budget, onder belasting | 2026-12-10 | Tibo | ✅ PASS |
| SEC-01 | negatief | Guest bereikt niets intern | 2026-12-10 | Tibo | ✅ PASS |
| SEC-02 | negatief | playtester/Staff bereikt geen beheer | 2026-12-03, 2026-12-10 | Tibo | ✅ PASS |
| MGT-01 | positief | IT via SSH (lab + Tailscale) | 2026-12-02, 2026-12-03 | Tibo | ✅ PASS |
| VPN-01 | positief | media-user via Tailscale → Traefik → Authentik → Jellyfin | 2026-12-08 | Tibo | ✅ PASS |
| VPN-02 | positief | playtester → game01:25565 via Tailscale | 2026-12-03 | Tibo | ✅ PASS |
| VPN-03 | negatief | media-only/niet-lid bereikt Minecraft niet via Tailscale | 2026-12-03, 2026-12-07, 2026-12-10 | Tibo, Mathiss | ✅ PASS |
| VPN-04 | gelaagd | proxy ja, Jellyfin nee, SSH nee | 2026-12-10 | Tibo | ✅ PASS |
| DNS-01 | positief | Split DNS voor jellyfin, map en minecraft | 2026-12-03 | Tibo | ✅ PASS |
| PRX-01 | positief | 5 routes via Traefik (lab + Tailscale) | 2026-12-03 → 2026-12-08 | Tibo | ✅ PASS |
| PRX-02 | negatief | 8096 niet rechtstreeks bereikbaar | 2026-12-08 | Tibo (M5: teammate) | ✅ PASS |
| PRX-03 | negatief | DB, join- en kaartbackend, dashboard niet breed bereikbaar | 2026-12-03 → 2026-12-10 | Tibo, Mathiss | ✅ PASS |
| WEB-01 | positief | join zonder login, lab + Tailscale | 2026-12-03, 2026-12-10 | Tibo | ✅ PASS |
| WEB-02 | segmentatie | join draait op media01, alleen edge01 bereikt 8081 | 2026-12-08, 2026-12-10 | Mathiss | ✅ PASS |
| JEL-01 | positief | OIDC-login + afspelen | 2026-12-08 | Tibo | ✅ PASS |
| JEL-02 | negatief | geen mediagroep → geen Jellyfin | 2026-12-08, 2026-12-10 | Tibo | ✅ PASS |
| IAM-01 | MFA | admin vereist IT-groep + TOTP | 2026-12-08 | Tibo | ✅ PASS |
| IAM-02 | negatief | header-spoofing omzeilt forward auth niet | 2026-12-08 | Tibo | ✅ PASS |
| IAM-03 | enrollment | uitnodiging → account in pending | 2026-12-08 | Tibo | ✅ PASS |
| IAM-04 | negatief | ongeldige, hergebruikte of verlopen uitnodiging geweigerd | 2026-12-08 | Tibo | ✅ PASS |
| IAM-05 | least privilege | pending heeft geen enkel recht | 2026-12-08 | Tibo | ✅ PASS |
| IAM-06 | lifecycle | goedkeuring en offboarding (Authentik + VPN + whitelist) | 2026-12-08, 2026-12-10 | Tibo | ✅ PASS |
| MAP-01 | positief | `pp-map-viewers` ziet de kaart | 2026-12-08 | Tibo | ✅ PASS |
| MAP-02 | negatief | ingelogd zonder `pp-map-viewers` → geweigerd | 2026-12-08 | Tibo | ✅ PASS |
| MAP-03 | segmentatie | kaartbackend niet rechtstreeks + geen header-vertrouwen | 2026-12-07, 2026-12-08 | Tibo | ✅ PASS |
| FAIL-01 | uitval | IdP weg → fail closed, join blijft | 2026-12-08, 2026-12-10 | Tibo | ✅ PASS |
| MC-01 | positief | toegelaten + gewhiteliste speler joint | 2026-12-03 | Tibo | ✅ PASS |
| MC-02 | negatief | niet-lid geweigerd via Tailscale, RCON dicht | 2026-12-03 | Tibo | ✅ PASS |

**Stand (2026-12-10):** alle 28 tests PASS. Geen enkele test is FAIL of BLOCKED.

---

## 3. Detail per test

### PVE-01 – resources binnen het budget

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-10 (20:04–20:14) / Tibo |
| Precondities | Jellyfin speelt een testvideo af als `test-media` (via Traefik). Minecraft draait. Het streamingverkeer loopt via edge01. |
| Actie | op elke VM: `nproc; uptime; free -m; df -h /; sudo docker stats --no-stream` |
| Verwacht | samen ≤ 5 vCPU, ≤ 10,5 GiB RAM, ≤ 50 GB disk. Elke container onder zijn limiet. |
| Werkelijk | 5 vCPU toegewezen. RAM in gebruik ± 4,3 / 10,1 GiB. Disk 12 / 49 GB. Alle containers onder hun limiet. |
| Status | **PASS** |
| Enforcement point | Proxmox-configuratie (cores, ballooning uit) + `mem_limit`/`cpus` in Compose |

Bewijs:

| VM | vCPU | Load 1 min | RAM gebruikt / totaal | Disk gebruikt / totaal |
|---|---:|---:|---|---|
| edge01 | 1 | 0,11 | 394 / 1469 MiB (27 %) | 2,1 / 9,2 GB |
| media01 | 2 | 0,35 | 1965 / 5427 MiB (36 %) | 6,3 / 28 GB |
| game01 | 2 | 1,13 | 1997 / 3417 MiB (58 %) | 3,6 / 12 GB |

- Jellyfin gebruikte maar **1,44 % CPU** tijdens het afspelen. Dat is **direct play**: er wordt niet getranscodeerd.
- Minecraft: 27,8 % CPU, 1,51 / 2,5 GiB.
- Traefik: 170 / 256 MiB (66 %). Dat staat als risico R-12 in het [risicoregister](risk-register.md).

Zie ook [resource-budget.md](../architecture/resource-budget.md).

---

### SEC-01 – Guest bereikt geen interne of managementzone

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-10 / Tibo |
| Definitie Guest | een niet-vertrouwd toestel **zonder tailnet-lidmaatschap** en **zonder toegang tot het labnetwerk**. Er is geen apart gast-VLAN; zie [zones-access-matrix.md](../network/zones-access-matrix.md). |
| Precondities | beheerderslaptop thuis, `tailscale down` ("Tailscale is stopped"), geen school-VPN |
| Actie | `Test-NetConnection` naar web, SSH, game en Authentik, op tailnet- en labadressen. `Resolve-DnsName jellyfin.pixelpeak.test`. |
| Verwacht | alles False, de naam wordt niet opgelost |
| Werkelijk | alles False, geen DNS-antwoord |
| Status | **PASS** |
| Enforcement point | Tailscale (alleen geauthenticeerde nodes, geen subnetrouter), het labnetwerk is niet gerouteerd vanaf het internet, `pp_host` |

| Doel | Verwacht | Werkelijk |
|---|---|---|
| `100.79.247.2:80` (Traefik, tailnet) | False | False |
| `100.95.194.38:22` (SSH media01, tailnet) | False | False |
| `100.84.147.116:25565` (Minecraft, tailnet) | False | False |
| `10.20.27.191:22` (SSH edge01, lab) | False | False |
| `10.20.27.192:9000` (Authentik-backend, lab) | False | False |
| `Resolve-DnsName jellyfin.pixelpeak.test` | geen antwoord | geen antwoord |

---

### SEC-02 – Staff/playtester bereikt geen beheerinterface

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-03 (SSH-deel) en 2026-12-10 (volledig) / Tibo |
| Definitie Staff | een tailnet- of labgebruiker **zonder** `group:it-admins` (Tailscale) en **zonder** `pp-it-admins` (Authentik) |
| Precondities | Tailscale-profiel `4dcc` (playtester, niet in `group:it-admins`). In de browser het Authentik-account `test-playtester`. |
| Actie | SSH-poort op de drie VM's, het Traefik-dashboard, de adminapp en de Authentik-beheerinterface proberen |
| Verwacht | elke beheerinterface geweigerd. Poort 80 bereikbaar (de bedoelde toegang). |
| Werkelijk | zoals verwacht |
| Status | **PASS** |

| Beheerinterface | Actie | Werkelijk | Enforcement point |
|---|---|---|---|
| SSH edge01 | `Test-NetConnection 100.79.247.2 -Port 22` | False (ping OK) | Tailscale-policy |
| SSH game01 | `Test-NetConnection 100.84.147.116 -Port 22` | False (ping OK) | Tailscale-policy |
| SSH media01 | `Test-NetConnection 100.95.194.38 -Port 22` | False, **ook geen ping**: de node is onzichtbaar | Tailscale-policy (geen grant naar `tag:media`) |
| Traefik-dashboard | `Test-NetConnection 100.79.247.2 -Port 8090` | False | entrypoint op 127.0.0.1 + `pp_host` |
| *referentie* Traefik web | `Test-NetConnection 100.79.247.2 -Port 80` | **True** | `autogroup:member` → `tag:edge:80` |
| adminapp | browser `http://admin.pixelpeak.test/` | "Toestemming geweigerd" | Authentik-binding `pp-it-admins` |
| Authentik-beheer | browser `http://auth.pixelpeak.test/if/admin/` | doorgestuurd naar de gebruikersinterface | Authentik (geen superuser) |

`tailscale status` als playtester toont alleen `edge01` en `game01`.

---

### MGT-01 – IT bereikt de VM's via SSH

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-02 (lab) en 2026-12-03 (Tailscale) / Tibo |
| Precondities | account `student` met sudo; hardening in `/etc/ssh/sshd_config.d/10-pixelpeak.conf`; profiel `aa03` (`group:it-admins`) |
| Actie | `ssh student@<lab-IP>` en `ssh student@<tailscale-IP>`, daarna `hostname; echo $SSH_CONNECTION` |
| Verwacht | inloggen lukt. Via Tailscale is de bron het 100.x-adres van de laptop. |
| Werkelijk | lukt op alle drie de VM's, via beide paden |
| Status | **PASS** |
| Enforcement point | `pp_host` (22 alleen vanaf 10.20.0.0/15 en `tailscale0`) + Tailscale-policy (`group:it-admins` → tcp:22) + sshd (`AllowUsers student`) |

Bewijs (`$SSH_CONNECTION` via Tailscale):

```
edge01   100.94.52.111 39678 100.79.247.2 22
media01  100.94.52.111 48180 100.95.194.38 22
game01   100.94.52.111 45890 100.84.147.116 22
```

Negatief deel (root): `ssh root@10.20.27.191` → `Permission denied`. In de log: `User root from 10.21.2.100 not allowed because not listed in AllowUsers`.

---

### VPN-01 – media-user bereikt Jellyfin extern via Traefik over Tailscale en moet nog altijd via Authentik

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 / Tibo |
| Precondities | laptop **thuis**, alleen via Tailscale verbonden (geen school-VPN); Authentik-account `test-media` (`pp-media-users`) |
| Actie | `http://jellyfin.pixelpeak.test/sso/OID/start/authentik` openen in een privévenster |
| Verwacht | DNS → 100.79.247.2 (tailnet-view), Traefik `web-ts`, een loginscherm van **Authentik**, daarna Jellyfin. De video speelt af. |
| Werkelijk | Authentik-login gevraagd, daarna in Jellyfin, het testbestand speelt af |
| Status | **PASS** |
| Enforcement point | Tailscale (`autogroup:member` → `tag:edge:80`) → Traefik → Authentik (binding `pp-media-users`) → plugin (Roles `pp-media-users`) |

---

### VPN-02 – playtester bereikt game01 op TCP/25565 via Tailscale

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-03 / Tibo |
| Precondities | profiel `4dcc` (`<playtester>@gmail.com`, lid van `group:minecraft`) |
| Actie | `Test-NetConnection 100.84.147.116 -Port 25565` |
| Verwacht | True |
| Werkelijk | `TcpTestSucceeded : True` (interface Tailscale) |
| Status | **PASS** |
| Enforcement point | Tailscale-grant `group:minecraft` → `tag:game` tcp:25565 |

Hertest na heronboarding (2026-12-10, IAM-06): opnieuw True.

---

### VPN-03 – media-only gebruiker bereikt Minecraft niet

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-03 (runtime) en 2026-12-07 (policy + zichtbaarheid) / Tibo · 2026-12-10 (live vanaf een tweede laptop) / Mathiss |
| Precondities | (a) het beheerderprofiel `aa03`: **niet** in `group:minecraft`; voor Minecraft is dat gelijk aan een media-only gebruiker. (b) de teammate: niet in `group:minecraft`. |
| Actie | (a) `Test-NetConnection 100.84.147.116 -Port 25565`; (b) een policytest in de Tailscale-console + `tailscale status` op game01; (c) Mathiss, niet in `group:minecraft`: `Test-NetConnection 100.84.147.116 -Port 25565 -InformationLevel Quiet` met Tailscale actief |
| Verwacht | False / deny / game01 onzichtbaar voor een media-only member |
| Werkelijk | (a) `TcpTestSucceeded : False`, ping True; (b) de policytest `deny: tag:game:25565` wordt geaccepteerd bij het opslaan. Toen de teammate nog een gewone member was, was game01 voor hem onzichtbaar. (c) `False` |
| Status | **PASS** |
| Enforcement point | Tailscale-policy (deny by omission) |

Waarom (a) volstaat als runtimebewijs: de policy maakt voor 25565 alleen onderscheid tussen "in `group:minecraft`" en "niet in `group:minecraft`". Een media-only gebruiker valt in dezelfde klasse als het beheerderprofiel.

---

### VPN-04 – gelaagd: proxy ja, Jellyfin nee, SSH nee

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-10 / Tibo |
| Precondities | profiel `4dcc` + Authentik `test-playtester` (alleen `pp-playtesters`) |
| Status | **PASS** |

| Laag | Actie | Verwacht | Werkelijk | Enforcement point |
|---|---|---|---|---|
| 1. netwerk → proxy | `Test-NetConnection 100.79.247.2 -Port 80` | True | True | Tailscale `autogroup:member` |
| 2. applicatie | `…/sso/OID/start/authentik` als `test-playtester` | geweigerd | "Toestemming geweigerd – test-playtester – Verzoek is geweigerd." | Authentik-binding `pp-media-users` |
| 3a. SSH-netwerk | `Test-NetConnection 100.79.247.2 -Port 22` | False | False | Tailscale-policy |
| 3b. SSH-account | profiel `aa03` (netwerk toegelaten): `ssh bestaatniet@100.79.247.2` | geweigerd | `Permission denied` → `Too many authentication failures` | sshd `AllowUsers`, `MaxAuthTries 3` |

**Afwijking (bewust, ADR-002):** "sleutel" in de testomschrijving. SSH gebruikt wachtwoordauthenticatie op vraag van de docent, met compenserende maatregelen. Zie [risk-register.md](risk-register.md) R-05.

---

### DNS-01 – Split DNS voor Jellyfin, de kaart en Minecraft

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-03 / Tibo |
| Precondities | Tailscale Split DNS: `pixelpeak.test` → `100.79.247.2`. `Clear-DnsClientCache`. |
| Actie | `Resolve-DnsName <naam>` (zonder `-Server`). `nslookup` negeert de Split DNS-regels van Windows. |
| Status | **PASS** |

| Naam | Identiteit | Verwacht | Werkelijk |
|---|---|---|---|
| `jellyfin.pixelpeak.test` | beheerder | 100.79.247.2 | 100.79.247.2 |
| `map.pixelpeak.test` | beheerder | 100.79.247.2 | 100.79.247.2 |
| `minecraft.pixelpeak.test` | playtester | 100.84.147.116 | 100.84.147.116 + de join op naam lukt |
| `google.com` | beheerder | extern antwoord (niet via CoreDNS) | extern antwoord |

Extra eigenschappen van de DNS-server (op `-Server 10.20.27.191`):
- een onbekende naam → NXDOMAIN;
- AAAA → NODATA (SOA);
- `google.com` → **REFUSED**: geen open resolver.

---

### PRX-01 – Traefik routeert alle vijf de hostnames

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | join + jellyfin 2026-12-03, map 2026-12-07, auth/map/admin met forward auth 2026-12-08 / Tibo |
| Actie | `curl.exe -sI http://<naam>/` via Tailscale (Split DNS) en `curl.exe -sI -H "Host: <naam>" http://10.20.27.191/` via het lab |
| Status | **PASS** |

| Hostname | Backend | Anoniem resultaat (lab én Tailscale) | Na de juiste login |
|---|---|---|---|
| `join.pixelpeak.test` | media01:8081 | 200 (publiek) | – |
| `jellyfin.pixelpeak.test` | media01:8096 | 200 (`/health` → `Healthy`) | Jellyfin via OIDC |
| `auth.pixelpeak.test` | media01:9000 | 302 → `/flows/-/default/authentication/?next=/` | Authentik-gebruikersinterface |
| `admin.pixelpeak.test` | media01:8082 | 302 → Authentik | adminapp (na TOTP) |
| `map.pixelpeak.test` | game01:8083 | 302 → Authentik | BlueMap-kaart |
| `bestaatniet.pixelpeak.test` | – | **404** van Traefik zelf (deny by omission) | – |

Extra bewijs:
- de security headers zijn aanwezig en de `Server`-header is weg;
- de WebSocket van Jellyfin geeft `101 Switching Protocols`;
- het Traefik-dashboard (via een SSH-tunnel) toont alle routers als *Success*, met 0 warnings en 0 errors.

---

### PRX-02 – Jellyfin 8096 niet rechtstreeks bereikbaar

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 / Tibo (de `DOCKER-USER`-regels zelf: teammate, M5) |
| Voormeting (2026-12-03) | laptop → `10.20.27.192:8096` = **True** (de afwijking die M5 nodig maakte) |
| Actie | laptop: `Test-NetConnection 10.20.27.192 -Port 8096`. edge01: `curl -sI http://10.20.27.192:8096/health`. |
| Verwacht | laptop False, edge01 200 |
| Werkelijk | laptop **False**; 25565 op het lab is True (referentie: het netwerk werkt). Jellyfin via Traefik werkt verder (JEL-01). |
| Status | **PASS** |
| Enforcement point | `DOCKER-USER` op media01 (alleen bron 10.20.27.191) + Tailscale-policytest `deny tag:media:8096` + `pp_host` |

---

### PRX-03 – database, uitnodigings- en kaartbackend en het dashboard niet breed bereikbaar

| Onderdeel | Datum | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|---|
| PostgreSQL | 2026-12-08 | `sudo ss -tlnp` op media01 | geen 5432 op de host | geen 5432 (alleen intern `5432/tcp` in het `internal`-netwerk) | PASS |
| Redis | 2026-12-08 | idem | geen 6379 op de host | geen 6379 | PASS |
| Authentik-backend 9000 | 2026-12-08 | laptop `Test-NetConnection 10.20.27.192 -Port 9000` | False | False | PASS |
| adminapp-backend 8082 | 2026-12-08 | idem, poort 8082 | False | False | PASS |
| kaartbackend 8083 | 2026-12-07 | laptop → `10.20.27.193:8083` | False | False (de LOG-regel `pp-map-drop:` met `SRC=10.21.2.100`) | PASS |
| Traefik-dashboard 8090 | 2026-12-03 | lab en Tailscale → 8090; `/dashboard/` via een publiek entrypoint | False / geen dashboard | False / 404 | PASS |
| uitnodigingsbackend 8081 | 2026-12-10 | laptop → `Test-NetConnection 10.20.27.192 -Port 8081` | False | False | PASS |
| hertest media01 (Mathiss) | 2026-12-10 | laptop → 8096, 5432, 6379, 8081, 8082, 9000, 9443 op 10.20.27.192 | alles False | alles False. 9443 is niet meer gepubliceerd | PASS |
| dashboard (hertest) | 2026-12-10 | laptop → `10.20.27.191:8080` en `:8090`; op edge01 `ss -tlnp` | False / alleen 127.0.0.1 | False / listener alleen op `127.0.0.1:8090`; via de SSH-tunnel werkt `/dashboard/` | PASS |

Bewijs dat edge01 de backends wél bereikt: `curl http://10.20.27.193:8083/` → 200, de outpost op 9000 → 302, 8082 → 200.

---

### WEB-01 – uitnodigingspagina zonder login (lab + Tailscale)

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-03 (en opnieuw tijdens FAIL-01 op 2026-12-10) / Tibo |
| Definitie "publiek" | elke testclient in het labbereik `10.20.0.0/16` + het school-VPN (komt binnen als `10.21.x.x`), en elk tailnetlid. **Niet** het internet (§3.4). |
| Actie | `curl.exe -sI http://join.pixelpeak.test/` (Tailscale) en `curl.exe -sI -H "Host: join.pixelpeak.test" http://10.20.27.191/` (lab) |
| Verwacht | 200, geen redirect naar een login |
| Werkelijk | 200 via beide paden, met de security headers en zonder `Server`-header |
| Status | **PASS** |

---

### WEB-02 – de uitnodigingspagina draait op media01 en alleen edge01 bereikt haar backend

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 en 2026-12-10 / Mathiss |
| Precondities | DOCKER-USER-regels op media01 actief (M5); de join-container healthy |
| Actie | (1) `docker ps` op media01; (2) op edge01: `curl -sI http://10.20.27.192:8081/`; (3) laptop: `Test-NetConnection 10.20.27.192 -Port 8081` |
| Verwacht | (1) de container draait op media01; (2) 200; (3) False |
| Werkelijk | (1) `10.20.27.192:8081->80/tcp`, healthy; (2) `HTTP/1.1 200 OK`; (3) `False` |
| Status | **PASS** |
| Enforcement point | DOCKER-USER op media01 (alleen bron 10.20.27.191) |

---

### JEL-01 – OIDC-login + afspelen

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 / Tibo |
| Precondities | provider `pp-jellyfin-provider` (vertrouwelijke client, strikte redirect-URI), plugin SSO 4.0.0.4, `extra_hosts` in de Jellyfin-container, SAMEORIGIN op de Jellyfin-route |
| Status | **PASS** |

| Deel | Actie | Werkelijk |
|---|---|---|
| JEL-01a: nieuwe login | privévenster → `/sso/OID/start/authentik` → Authentik-login `test-media` | in Jellyfin |
| authorization code flow | Jellyfin-log: `Processing response` → `Is request linking: False` | code ingewisseld, server-naar-server (container → edge01 → Traefik → Authentik) |
| JEL-01b: SSO | ingelogd op `auth.pixelpeak.test` → tegel "Jellyfin" | **geen tweede login**, meteen in Jellyfin |
| afspelen | testbestand openen | speelt af, direct play (1,44 % CPU, zie PVE-01) |
| sessie bij een IdP-storing | zie FAIL-01 | een nieuwe login → 500; een bestaande Jellyfin-sessie blijft werken |

**Logout- en sessiegedrag:**
- De Authentik-sessie en de Jellyfin-sessie staan los van elkaar.
- Uitloggen in Jellyfin trekt het Jellyfin-token in. Waargenomen op 2026-12-03: na het uitloggen gaf de volgende login een nieuw token.
- Een nieuwe login via `/sso/OID/start/authentik` hergebruikt een nog geldige Authentik-sessie (SSO).
- **Verwacht, nog niet apart getest:** een account dat in Authentik gedeactiveerd is, kan geen **nieuwe** Jellyfin-login meer starten. Een al **bestaande** Jellyfin-sessie blijft werken tot het Jellyfin-token vervalt of de beheerder het toestel verwijdert. Dit is risico R-09 in het [risicoregister](risk-register.md).
- ⏳ Aan te vullen vóór de verdediging (§6.8): `test-media` inloggen in Jellyfin → deactiveren in Authentik → (a) blijft het lopende Jellyfin-venster werken? (b) lukt een nieuwe SSO-login in een privévenster? Noteer het resultaat hier.

---

### JEL-02 – playtester zonder mediagroep krijgt geen Jellyfin

| Datum | Identiteit | Actie | Werkelijk | Status |
|---|---|---|---|---|
| 2026-12-08 | `test-map` (alleen `pp-map-viewers`) | `/sso/OID/start/authentik` | Authentik: "Verzoek is geweigerd". Er wordt **geen** Jellyfin-gebruiker aangemaakt. | PASS |
| 2026-12-10 | `test-playtester` (alleen `pp-playtesters`) | idem | "Toestemming geweigerd – test-playtester – Verzoek is geweigerd." | PASS |

Enforcement point: de Authentik-binding `pp-media-users` op de applicatie `pp-jellyfin`. De tweede controle zit in het plugin (Roles = `pp-media-users`). Controle achteraf: in Jellyfin bestaan alleen `root` (break-glass) en `test-media`.

---

### IAM-01 – adminapp vereist de IT-groep + TOTP

| Deel | Identiteit | Actie | Verwacht | Werkelijk | Status |
|---|---|---|---|---|---|
| anoniem | – | `curl.exe http://admin.pixelpeak.test/` | 302 | 302 → `/application/o/authorize/…` | PASS |
| a | `test-media` | login in een privévenster | geweigerd | "Toestemming geweigerd", **zonder TOTP-vraag** | PASS |
| b | `test-it`, eerste keer | login | TOTP instellen verplicht | een QR-code getoond (niet gescreenshot), daarna toegang | PASS |
| c | `test-it`, tweede keer | nieuw privévenster | een 6-cijferige code gevraagd | gevraagd | PASS |
| d | `test-it` | code `000000` | geweigerd + opnieuw proberen | geweigerd | PASS |
| e | `test-it` | de juiste code | adminapp | adminapp getoond | PASS |

Datum / uitvoerder: 2026-12-08 / Tibo. Enforcement point: de binding `pp-it-admins` (eerst) → de autorisatieflow `pp-admin-authorization` met de stage `pp-admin-totp-validate` (`seconds=0`, alleen TOTP).

Geredigeerd bewijs uit de adminapp (header lab):

```
X-Authentik-Username   test-it
X-Authentik-Groups     pp-it-admins
X-Authentik-Uid        <hash>
X-Forwarded-Host       admin.pixelpeak.test
```

---

### IAM-02 – een zelf aangeleverde identity-header omzeilt forward auth niet

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 / Tibo |
| Precondities | niet ingelogd |
| Status | **PASS** |

| Poging | Commando | Werkelijk |
|---|---|---|
| valse identiteit | `curl.exe -H "X-authentik-username: akadmin" -H "X-authentik-groups: pp-map-viewers\|authentik Admins" http://map.pixelpeak.test/` | **302** naar Authentik |
| valse forwardheaders | `curl.exe -H "X-Forwarded-Host: auth.pixelpeak.test" -H "X-Forwarded-Uri: /outpost.goauthentik.io/callback" http://map.pixelpeak.test/` | **302** |
| de backend rechtstreeks (met headers) | laptop → `10.20.27.193:8083` / `10.20.27.192:8082` | geen TCP-verbinding (`DOCKER-USER`) |

Waarom het faalt voor de aanvaller:
1. de outpost beslist alleen op basis van **zijn eigen sessiecookie**;
2. `trustForwardHeader: false` → Traefik zet zelf `X-Forwarded-*`;
3. `authResponseHeaders` → Traefik overschrijft `X-authentik-*` met de waarden van Authentik;
4. `aliasHeadersStrategy: delete` → varianten zoals `X_authentik_username` worden verwijderd;
5. de backend is alleen bereikbaar vanaf edge01.

---

### IAM-03 – een geldige uitnodiging maakt een account in `pp-pending-players`

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 / Tibo |
| Precondities | flow `pp-enrollment`; uitnodiging `kandidaat-test-01`, eenmalig, verloopt na 1 dag. De link is **niet** bewaard. |
| Actie | privévenster → de uitnodigingslink → het formulier |
| Verwacht | account aangemaakt + ingelogd, **alleen** `pp-pending-players`, geen apps |
| Werkelijk | "Geen beschikbare toepassingen". Groepen: alleen `pp-pending-players`. Superuser: Nee. De uitnodiging is verdwenen uit de lijst (verbruikt). |
| Audit | `Model created` (Authenticated as **Anonymous user**), `User was written to`, `Login` |
| Status | **PASS** |

Tweede run met het wachtwoordbeleid (`kandidaat-test-02`):
- een zwak wachtwoord → "Wachtwoord te zwak: minstens 12 tekens en niet eenvoudig te raden.";
- een sterke wachtwoordzin → het account wordt aangemaakt.

---

### IAM-04 – ongeldige, verlopen of hergebruikte uitnodiging geweigerd

| Deel | Actie | Werkelijk | Status |
|---|---|---|---|
| a: zonder uitnodiging | `http://auth.pixelpeak.test/if/flow/pp-enrollment/` | "Aanvraag is geweigerd. Ongeldige uitnodiging/uitnodiging niet gevonden" | PASS |
| b: hergebruik | dezelfde (verbruikte) link in een nieuw privévenster | geweigerd | PASS |
| c: verlopen | een uitnodiging met een vervaldatum in het verleden | geweigerd | PASS |

Datum / uitvoerder: 2026-12-08 / Tibo. Enforcement point: de invitation stage met **"Doorgaan zonder uitnodiging" = UIT**.

---

### IAM-05 – pending krijgt geen Jellyfin-, kaart-, Minecraft- of beheerrechten

| Dienst | Identiteit | Actie | Werkelijk | Enforcement point |
|---|---|---|---|---|
| Authentik-bibliotheek | `test-pending` | inloggen | leeg dashboard | geen bindings |
| kaart | `test-pending` | `http://map.pixelpeak.test/` | "Verzoek is geweigerd" | binding `pp-map-viewers` |
| admin | `test-pending` | `http://admin.pixelpeak.test/` | "Verzoek is geweigerd" | binding `pp-it-admins` |
| Jellyfin | `test-pending` | de URL **rechtstreeks** ingetypt: `/sso/OID/start/authentik` | "Toestemming geweigerd" | binding `pp-media-users` |
| Minecraft | (pending heeft geen Tailscale-groep en geen whitelist) | – | geen netwerk- en geen spelrecht | Tailscale-policy + whitelist |

Datum / uitvoerder: 2026-12-08 / Tibo. **PASS.** Les: een verborgen tegel is geen toegangscontrole, daarom is ook de directe URL getest.

---

### IAM-06 – goedkeuring en offboarding wijzigen alleen de bedoelde rechten

**Deel A – Authentik (2026-12-08, Tibo, account `kanidaat-test-02`)**

| Tijd | Actie | Audit-event | Effect |
|---|---|---|---|
| 20:49:20 | registratie via de uitnodiging | `Model created` / `User was written to` / `Login` (Anonymous) | pending |
| 20:52:26 | goedkeuring: + `pp-map-viewers` | `Model updated` group `pp-map-viewers`, `add_user` (akadmin) | kaart toegelaten (MAP-01) |
| 20:52:33 | uit `pp-pending-players` | `Model updated` (akadmin) | – |
| 20:57:08 | login van de testgebruiker | `Login` | lopende sessie |
| 20:57:46 | **deactivering** | `Model updated` (akadmin) | de lopende sessie stopt bij de volgende request (F5 → loginscherm) |
| 20:58:03 | nieuwe login | **`Failed login`** | "ongeldig wachtwoord" (geen user enumeration) |

**Deel B – VPN + whitelist (2026-12-10, Tibo, profiel `4dcc` + `<speler>`)**

| Stap | Actie | Werkelijk | Status |
|---|---|---|---|
| nulmeting | 25565 / 80 | True / True | – |
| offboarding VPN | `group:minecraft: []` + de policytest naar deny, in **één** save | 25565 → False (na enkele seconden propagatie), game01 onzichtbaar | PASS |
| ander recht blijft | 80 | True | PASS |
| offboarding whitelist | `MC_WHITELIST=` + `docker compose up -d` | `whitelist.json` = `[]`; `map-web` bleef Running | PASS |
| heronboarding | `.env` terug (chmod 600) + de policy terug | 25565 True, game01 zichtbaar | PASS |

**Status: PASS.** Alleen de bedoelde rechten veranderden. Web/DNS (`autogroup:member`) en de kaartdienst bleven onaangeroerd.

---

### MAP-01 – lid van `pp-map-viewers` ziet de kaart

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-08 / Tibo |
| Identiteit | `kanidaat-test-02` (goedgekeurd naar `pp-map-viewers`) |
| Actie | privévenster → `http://map.pixelpeak.test/` → Authentik-login |
| Werkelijk | de BlueMap-kaart van de labowereld (game01, gerenderd op 2026-12-07) |
| Status | **PASS** |

---

### MAP-02 – ingelogd zonder `pp-map-viewers` → geweigerd

| Deel | Identiteit | Werkelijk | Status |
|---|---|---|---|
| a: anoniem | – (`curl.exe`) | 302 naar Authentik (vóór de forward auth was dat 200) | PASS |
| b: ingelogd, geen lid | `test-media` | "Toestemming geweigerd – test-media – Verzoek is geweigerd." | PASS |
| c: pending | `test-pending` | "Verzoek is geweigerd" | PASS |

**Valkuil (gedocumenteerd):** bij de eerste poging toonde de browser het BlueMap-logo uit de **cache**. Met de cache uitgeschakeld en een harde herlaadbeurt verschijnt de weigering. De datarequests waren al geweigerd, dus er lekte **geen** kaartdata.

---

### MAP-03 – kaartbackend niet rechtstreeks + vertrouwt geen headers

| Deel | Actie | Werkelijk | Status |
|---|---|---|---|
| netwerk | laptop → `10.20.27.193:8083` | False; LOG `pp-map-drop: … SRC=10.21.2.100 DST=172.18.0.3 DPT=8080` | PASS |
| edge01 mag wel | `curl http://10.20.27.193:8083/` | 200 | PASS |
| na een reboot | idem | regels terug via `pp-docker-user.service` | PASS |
| Tailscale-laag | policytest `deny tag:game:8083` (ook voor admins) | geaccepteerd | PASS |
| geen header-vertrouwen | nginx serveert statische bestanden en leest geen identity-headers; spoofing → 302 (IAM-02) | – | PASS |
| draait niet op edge01 | `docker ps` op game01 toont `map-web`; Traefik-service → `10.20.27.193:8083` | – | PASS |

Datum / uitvoerder: 2026-12-07 / 2026-12-08, Tibo.

---

### FAIL-01 – IdP/outpost weg → fail closed, join blijft

**Methode:** een tijdelijke nftables-tabel op **edge01** blokkeert edge01 → media01:9000. media01 blijft onaangeroerd.

```bash
sudo nft add table inet pp-failtest
sudo nft add chain inet pp-failtest out '{ type filter hook output priority 0; }'
sudo nft add rule  inet pp-failtest out ip daddr 10.20.27.192 tcp dport 9000 counter reject with tcp reset
# ... testen ...
sudo nft delete table inet pp-failtest
```

| Route (anoniem, laptop) | Verwacht | Werkelijk | Status |
|---|---|---|---|
| `map.pixelpeak.test` | 5xx, geen inhoud | **500** | PASS |
| `admin.pixelpeak.test` | 5xx | **500** | PASS |
| `jellyfin…/sso/OID/start/authentik` (nieuwe login) | geen login | **500** | PASS |
| `auth.pixelpeak.test` | onbereikbaar | **503** | PASS |
| `join.pixelpeak.test` | **blijft 200** | **200** | PASS |
| na het opruimen | 302 | 302, zonder herstart | PASS |

Datum / uitvoerder: 2026-12-08 (kaart) en 2026-12-10 (alle routes) / Tibo. Tellers: `out` 35 pakketten (12-08) en 6 pakketten (12-10). De `forward`-chain bleef 0: Traefik draait met `network_mode: host`, dus het verkeer gaat via de output-hook.

**Bestaande sessies:** een open Jellyfin-sessie blijft werken (Jellyfin heeft een eigen token). Forward-auth-routes falen ook mét een geldige cookie, want de outpost kan die niet controleren. Zie [incident-report.md](../operations/incident-report.md) §B voor een echte storing die hetzelfde gedrag bevestigde.

---

### MC-01 – toegelaten en gewhiteliste playtester joint

| Veld | Inhoud |
|---|---|
| Datum / uitvoerder | 2026-12-03 / Tibo |
| Precondities | profiel `4dcc` (`group:minecraft`); `<speler>` op de whitelist; Minecraft Java 26.3 met een gekochte licentie |
| Actie | joinen op `100.84.147.116` en daarna op `minecraft.pixelpeak.test` |
| Werkelijk | in de wereld (F3: `Minecraft 26.3 (26.3/vanilla)`) |
| Status | **PASS** |

Serverlog (geredigeerd):

```
UUID of player <speler> is 77cc…
<speler>[/100.123.214.111:12388] logged in …
<speler> joined the game
```

Behoud van de wereld: `docker compose down` + `up -d` (een nieuwe container, hetzelfde volume) → het spoor op dezelfde coördinaten is er nog. **PASS.**

---

### MC-02 – niet-lid geweigerd via Tailscale, RCON niet bereikbaar

| Deel | Identiteit | Actie | Werkelijk | Status |
|---|---|---|---|---|
| niet-lid via Tailscale | `aa03` (niet in `group:minecraft`) | `Test-NetConnection 100.84.147.116 -Port 25565` | False (ping True) | PASS |
| hetzelfde account via het lab | `aa03` + de gewhiteliste speler | join op `10.20.27.193` | lukt: het labpad heeft bewust alleen de whitelist als controle | (illustratie) |
| RCON lab | `4dcc` | `Test-NetConnection 10.20.27.193 -Port 25575` | False | PASS |
| RCON Tailscale | `4dcc` | `Test-NetConnection 100.84.147.116 -Port 25575` | False | PASS |
| RCON-configuratie | – | `server.properties` | `enable-rcon=false`, er luistert niets op 25575 | PASS |

Datum / uitvoerder: 2026-12-03 / Tibo.

---

## 4. Afwijkingen en opvolging

| # | Afwijking | Test | Opvolging |
|---|---|---|---|
| 1 | 8096/8081/9000 waren rechtstreeks bereikbaar (2026-12-03) | PRX-02/03, WEB-02 | opgelost door M5 `DOCKER-USER` (teammate, 2026-12-08); het formele 8081-bewijs is nog open |
| 2 | Jellyfin-token in de access log | PRX-01 | [incident-report.md](../operations/incident-report.md) §A |
| 3 | SSH met een wachtwoord in plaats van sleutels | VPN-04, MGT-01 | ADR-002 + R-05, een bewuste afwijking |
| 4 | gedeeld `akadmin` in de audit | IAM-06 | R-04, een aanvaard risico |
| 5 | Authentik 503 na het roteren van het DB-wachtwoord (2026-12-10) | FAIL-01 (onbedoeld) | [incident-report.md](../operations/incident-report.md) §B |

> Hebben jullie GitHub-issues aangemaakt? Zet dan de issuenummers in deze tabel (bv. `#7`). Zo is elke afwijking traceerbaar (§7, laatste punt).
