# Bijdrageoverzicht en reflectienota per teamlid (§4, §9)

> Een duo, met toestemming van de docent. Elk teamlid bouwde technisch mee. Tests buiten de eigen hoofdtaak zijn gemarkeerd met ✱.
> ⚠️ **De sectie van elk teamlid wordt door dat teamlid zelf nagelezen en aangevuld.** De reflectie schrijft elk lid in eigen woorden.

---

## Tibo

**Primaire rol:** netwerk en infrastructuur + platform (edge01, game01) + de identity-koppelingen.

| Laag | Bijdrage | Bewijs |
|---|---|---|
| Proxmox / VM's | de node verkend, de basis-VM, Debian-installatie, 3 Full Clones, personalisatie, de schijven vergroot, de vCPU-fout opgelost | werklog 2026-12-01/03, PVE-01 |
| beheer | SSH-hardening op alle VM's, nftables `pp_host` + drop-in, Docker op alle VM's | MGT-01, werklog 2026-12-02 |
| VPN | het tailnet, de policy met grants + tests, de 3 nodes, de testidentiteiten, de padanalyse, de zichtbaarheidstabel, de teammate als reservebeheerder | VPN-02/03, SEC-02, [tailscale-policy.md](../access/tailscale-policy.md) |
| game01 | Minecraft (compose, de whitelist via `.env`, RCON uit), de BlueMap-kaart, `DOCKER-USER` + systemd-unit, de reboottest | MC-01/02, MAP-03 |
| edge01 | CoreDNS split-horizon, Split DNS, Traefik (alle routes, headers, dashboard, access log), `ip_nonlocal_bind`, de reboottest | DNS-01, PRX-01/03 |
| identity | de route `auth.`, de enrollmentflow + het wachtwoordbeleid, goedkeuring/offboarding + audit, forward auth voor de kaart en admin, TOTP step-up, de OIDC-provider + plugin voor Jellyfin (✱ op media01, met akkoord) | IAM-01..06, MAP-01/02, JEL-01/02 |
| tests | SEC-01, SEC-02, VPN-01, VPN-04, FAIL-01 (✱ media01-routes), PVE-01, IAM-06 deel B | [acceptance-tests.md](../testing/acceptance-tests.md) |
| incidenten | incident A (token) gevonden en opgelost; incident B afgebakend tot de root cause (✱ media01, alleen-lezen) | [incident-report.md](../operations/incident-report.md) |
| documentatie | de werklog en de §9-documentatie | – |

**Reflectie**

*Wat ging goed*
- Ik bouwde laag per laag en ging pas verder als zowel een positieve als een negatieve test slaagde. Daardoor wist ik bij een fout meestal meteen in welke laag het probleem zat.
- De tests in de Tailscale-policy vingen fouten op vóór het opslaan. Toen ik per ongeluk een voorbeeld-e-mailadres had laten staan en de groep leeg was, faalde de test en weigerde Tailscale de policy op te slaan. Een foutieve policy ging zo nooit live.
- Secrets heb ik consequent geredigeerd in de werklog en de screenshots. Er is niets in Git terechtgekomen dat geroteerd moest worden.

*Wat zou ik anders doen*
- Git en issues vanaf de eerste dag gebruiken. Nu is de werklog de enige chronologische bron, en dat maakt de traceerbaarheid zwakker.
- Persoonlijke beheeraccounts aanmaken in plaats van het gedeelde `student` en `akadmin`. Achteraf is dat moeilijk te veranderen, en de audit toont nu het account en niet de persoon.
- Een logconfiguratie meteen testen met een echte gevoelige aanvraag. Het token in de access log (incident A) had ik zo kunnen vermijden.

*Wat heb ik geleerd*
- Netwerkbereik, authenticatie en autorisatie zijn drie verschillende dingen. Dat iemand de kaart kan bereiken via Tailscale, betekent niet dat hij ze mag zien. Dat beslist Authentik.
- Een gepubliceerde Docker-poort loopt via DNAT en FORWARD en omzeilt zo mijn host-firewall. Daarom zijn de `DOCKER-USER`-regels nodig.
- Niet alleen kijken *of* iets geweigerd wordt, maar in de logs controleren *waarom*. Mijn SSH-instellingen stonden eerst in de clientconfig (`ssh_config.d`) in plaats van de serverconfig (`sshd_config.d`). Root werd toch geweigerd, maar om een andere reden. `sshd -T` toonde wat echt actief was.
- Een gepubliceerde poort bewijst alleen dat Docker luistert, niet dat de applicatie werkt. Daarom test ik ook functioneel met `curl`.
- Na het klonen de resources in de VM zelf controleren (`nproc`, `free -h`), niet alleen in Proxmox. Zo vond ik de fout met de vCPU's.
- Een security-header kan legitieme functionaliteit breken (SAMEORIGIN voor Jellyfin). Dan versoepel ik alleen voor die ene route, en niet overal.

*Resterende risico's die ik kan toelichten:* R-02, R-05, R-06, R-12 (zie het [risicoregister](../testing/risk-register.md)).

---

## Mathiss

**Primaire rol:** platform en applicaties op media01.

### Mijn bijdrage

Mijn werk concentreerde zich op `media01`: ik controleerde de toegang en netwerkstatus, installeerde Jellyfin en Authentik, publiceerde de uitnodigingspagina en adminapp en voerde M5-backendsegmentatie in. In Authentik maakte ik de vijf opdrachtgroepen (`pp-pending-players`, `pp-playtesters`, `pp-map-viewers`, `pp-media-users`, `pp-it-admins`) en de vijf bijbehorende testidentiteiten aan. Ook documenteerde ik de installatie, controles en incidenten. De VM's en een deel van de basisinfrastructuur waren al beschikbaar; het aanmaken daarvan reken ik niet als mijn eigen werk.

| Laag | Bijdrage | Bewijs |
|---|---|---|
| media01 – Jellyfin (M1) | de container (`10.11.3`), media read-only, legale testmedia, het break-glass-account `root` | werklog 2026-12-03, JEL-01 |
| media01 – uitnodigingspagina (M4) | statische HTML/CSS (playtest, voorwaarden, gedragsregels, "alleen met een uitnodiging", "registratie ≠ toelating"); de poortfout samen met Tibo opgelost | WEB-01 |
| media01 – Authentik (M2) | server + worker + PostgreSQL + Redis `2025.10.0`, Docker-netwerken (DB **internal**), geen DB-poort, de initial setup, de vijf `pp-`-groepen en de vijf testaccounts | werklog 2026-12-08 (controle), PRX-03 |
| media01 – adminapp | het header lab (`PixelPeakHeaderLab`), toont de ontvangen identity-headers | IAM-01 |
| media01 – Compose-bestanden | Compose-bestanden voor Authentik, adminapp en de uitnodigingspagina aan de repo toegevoegd | `media01/authentik/compose.yml`, `media01/adminapp/compose.yml`, `media01/join-page/compose.yml` |
| media01 – `DOCKER-USER` (M5) | 8096/8082/9000 (+ 8081) alleen vanaf edge01, persistent | PRX-02 |
| beheer | reservebeheerder in Tailscale (`group:it-admins`, consolerol Admin) | – |
| security | de gedeelde secrets geroteerd; het PostgreSQL-wachtwoord in de DB gelijkgezet (incident B) | incident B |
| hardening media01 (2026-12-10) | `.env` van Authentik van 640 naar 600; PG-wachtwoord en `AUTHENTIK_SECRET_KEY` geroteerd; publicatie 9443 verwijderd; `AUTHENTIK_LISTEN__TRUSTED_PROXY_CIDRS=10.20.27.191/32` (in `.env` én onder `environment:`, gecontroleerd met `docker inspect`); Jellyfin Known proxies = 10.20.27.191; nginx vastgepind op een digest | R-01, R-03, R-15, R-21, R-22 |
| tests (2026-12-10) | hertest van alle media01-poorten vanaf de laptop (alles False), WEB-02, het 8081-deel van PRX-03, VPN-03 live, het dashboard alleen op 127.0.0.1 | WEB-02, PRX-03, VPN-03 |

### Uitgevoerde controles

| Datum | Werk en controles |
|---|---|
| 4 december 2026 | M0: ping, SSH-poort 22, SSH-login, hostnaam, interfaces en Tailscale-status gecontroleerd. M1: Jellyfin gestart, health en poortbinding nagekeken en testvideo afgespeeld. |
| 6 december 2026 | M2: Authentik-stack gestart; beheerlogin, vijf groepen, vijf testaccounts en basislogin gecontroleerd. |
| 8 december 2026 | M5: backendtoegang vanaf `edge01` getest, directe toegang vanaf Windows getest en na reboot gecontroleerd dat containers en firewallregels actief bleven. |
| 10 december 2026 | Hardening: secrets geroteerd, Authentik-poort 9443 verwijderd, proxyvertrouwen gecontroleerd, nginx op digest vastgezet en negatieve/positieve netwerk- en browsercontroles herhaald. |

### Reflectie

**Wat ging goed**
- Ik werkte systematisch: eerst verzamelde ik de nodige informatie, daarna voerde ik de opdracht of het commando uit en controleerde ik de uitvoer. Als daaruit een probleem bleek, onderzocht ik de oorzaak en loste ik die gericht op.
- Ik heb problemen niet opgelost door configuraties zomaar te overschrijven. Bij de nginx-healthcheck en het Compose-containernaamconflict heb ik eerst de oorzaak gevonden en daarna een gerichte aanpassing gedaan.
- Ik heb de M5-regels in beide richtingen getest. `edge01` kreeg succesvolle HTTP-antwoorden van de backenddiensten, terwijl directe verbindingen vanaf Windows werden geblokkeerd. Na een reboot werkte die scheiding nog steeds.
- Na de hardening heb ik niet alleen de Compose-syntax gecontroleerd, maar ook de draaiende Authentik-containers, de proxy-instelling en de bereikbaarheid opnieuw getest.
- Ik heb wijzigingen stapsgewijs uitgevoerd en vastgelegd. Daardoor kan ik de uiteindelijke instellingen en testresultaten terugvinden en uitleggen waarom een controle slaagde of faalde.

**Wat zou ik anders doen**
- Ik zou secrets vanaf het begin alleen in een passwordmanager en een afgeschermd `.env`-bestand bewaren. Eerder belandde een secret in gedeelde documentatie; daardoor moesten waarden worden geroteerd en oude vermeldingen worden opgespoord.
- Voor elke Compose-stack zou ik meteen een eigen directory en expliciete projectnaam kiezen. Dat voorkomt onduidelijkheid over welke stack een container beheert en verkleint de kans op containernaamconflicten.
- Ik zou vooraf de Compose-configuratie en healthcheck valideren, dan de service starten en direct zowel de toegestane als de geblokkeerde netwerkroute testen.
- Tijdens het werk zou ik actuele, secret-vrije configuratiebestanden en bewijs meteen in de repository bijhouden. Dan is sneller duidelijk of repo en live-VM nog overeenkomen.

**Wat ik heb geleerd**
- Gepubliceerde Docker-poorten lopen via forwarding en worden niet noodzakelijk door de host-input-chain gefilterd. Daarom zijn regels in `DOCKER-USER` nodig om verkeer naar gepubliceerde backendpoorten te beperken.
- Een waarde in `.env` komt niet vanzelf in een container terecht. De Compose-service moet die variabele ook onder `environment:` doorgeven.
- Een geroteerd databasewachtwoord moet overeenkomen in PostgreSQL én in `.env`; bij incident B veroorzaakte verschil tussen die waarden authenticatiefouten.
- Compose-syntaxvalidatie alleen bewijst niet dat een dienst goed werkt. Ik controleer ook containerstatus, runtime-omgeving en positieve én negatieve netwerktests.

**Component buiten mijn hoofdtaak dat ik kan uitleggen (§11)**

Ik kan de reverse proxy Traefik op `edge01` uitleggen. Een gebruiker gaat naar een hostname; Traefik ontvangt het HTTP-verzoek en routeert het naar de juiste backenddienst. De firewallregels op `media01` laten de gepubliceerde backends alleen verkeer vanaf edge01 (`10.20.27.191`) toe. Zo gaat eindgebruikersverkeer via de proxy en niet rechtstreeks naar de backend. De positieve HTTP-tests vanaf `edge01` en de geblokkeerde TCP-tests vanaf Windows demonstreren dit verschil.

---

## Gezamenlijk

| Onderwerp | Hoe samengewerkt |
|---|---|
| het poortcontract edge01 ↔ media01 | vooraf afgesproken, alleen samen gewijzigd |
| de VM van de ander | alleen leescommando's, wijzigingen alleen met akkoord (bv. `extra_hosts` in Jellyfin) |
| Jellyfin-OIDC | Tibo de configuratie, Mathiss de container en het akkoord |
| de beslissing over het gedeelde `akadmin` | samen genomen (ADR-011) |
| de demo-oefening | ⏳ samen; elk moet de volledige keten kunnen uitleggen (§11) |
