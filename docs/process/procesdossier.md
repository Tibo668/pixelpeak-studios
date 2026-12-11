# Procesdossier (§9.1)

> **Wat dit is:** hoe onze oplossing stap voor stap is ontstaan. Per laag: wat we deden, waarom, welke fouten we maakten, hoe we bijstuurden, en wanneer een laag "klaar" was.
> **Wat dit niet is:** een kopie van de werklog. De werklog ([`werklog.md`](werklog.md)) bevat alle ruwe details, commando's en output. Dit dossier vat samen en verwijst door.
> **Team:** duo (toestemming docent): Tibo en Mathiss. Zie het [bijdrageoverzicht](bijdrageoverzicht.md).

---

## 1. Aanpak

- **"Traag en goed":** liever een kleinere, volledig geteste scope dan snel en slordig. Na de vervroegde deadline: eerst de verplichte kern, daarna de verfijning.
- **Werkwijze per stap:** plannen (wat/waarom) → uitvoeren → **controleren** (positief én negatief) → noteren in de werklog → pas dan verder.
- **Taakverdeling:**
  - Tibo: Proxmox, VM's, netwerk, VPN, edge01, game01, en later ook de identity-koppelingen;
  - Mathiss: media01 (Jellyfin, Authentik-basis, uitnodigingspagina, adminapp, `DOCKER-USER`).
  - Op de VM van de ander voeren we alleen leescommando's uit, tenzij anders afgesproken.
  - Er is een vast **poortcontract** tussen edge01 en de backends.

---

## 2. Chronologische bouwvolgorde per laag

```mermaid
gantt
    dateFormat  YYYY-MM-DD
    axisFormat  %d/%m
    section VM's
    Proxmox, basis-VM, klonen        :done, 2026-12-01, 1d
    section Netwerk + beheer
    SSH-hardening, nftables, Docker  :done, 2026-12-02, 1d
    section VPN
    Tailscale + policy + tests       :done, 2026-12-03, 1d
    Padanalyse + zichtbaarheid       :done, 2026-12-07, 1d
    section Applicaties
    Minecraft                        :done, 2026-12-03, 1d
    media01 Jellyfin, join (M1/M4)   :done, 2026-12-03, 2d
    Authentik-basis, adminapp (M2)   :done, 2026-12-04, 3d
    Wereldkaart                      :done, 2026-12-07, 1d
    section Reverse proxy
    DNS + Traefik + routes           :done, 2026-12-03, 1d
    DOCKER-USER game01 / media01     :done, 2026-12-07, 2d
    section Identity
    Enrollment + lifecycle           :done, 2026-12-08, 1d
    Forward auth kaart + admin/TOTP  :done, 2026-12-08, 1d
    Jellyfin OIDC                    :done, 2026-12-08, 1d
    section Tests + docs
    Negatieve tests, FAIL-01, PVE-01 :done, 2026-12-10, 1d
    Documentatie                     :active, 2026-12-10, 2d
```

### 2.1 VM's (2026-12-01)

| Stap | Wat | Waarom | Controle "klaar" |
|---|---|---|---|
| verkennen | Proxmox-node bekeken, niets gewijzigd | de grenzen kennen (5 cores, 14,6 GiB, 72 GiB) | – |
| basis-VM | Debian 13 netinst, alleen SSH + de standaardtools, root vergrendeld | minimale software, één keer installeren | `sudo passwd -S root` = L, `su -` faalt |
| klonen | 3 × Full Clone, gepersonaliseerd | identiek en reproduceerbaar (ADR-001) | hostname, IP /16, gateway-ping |
| schijf | swap verwijderd, `growpart` + `resize2fs` op media01/game01 | anders maar 9,4 GiB bruikbaar | `lsblk`, `df -h` |

**Fouten en bijsturing:**
- de schijf groeide niet: de swap-partitie stond achter `sda1`. We vergeleken drie opties en kozen voor het verwijderen van de swap;
- `growpart /dev/sda1` → verkeerde syntax (de schijf en het nummer moeten apart);
- een commando werd getypt terwijl het vorige nog liep → **les: wachten op de prompt**.

### 2.2 Netwerk en beheer (2026-12-02)

| Stap | Wat | Controle "klaar" |
|---|---|---|
| SSH | `10-pixelpeak.conf` (ADR-002) | `sshd -T`; root → `not listed in AllowUsers` in `journalctl` |
| firewall | `inet pp_host`, policy drop, SSH alleen vanaf lab + VPN | TCP/8000 → False **en** gelogd; persistent na een reboot |
| Docker | de officiële repo, geen `docker`-groep | `hello-world`, `busybox ping` |

**Fouten en bijsturing:**
- het SSH-bestand stond eerst in `ssh_config.d` (de client) in plaats van `sshd_config.d`. Root werd toch geweigerd, maar om de **verkeerde reden** (de vergrendelde root). **Les:** in de log kijken *waarom* iets geweigerd wordt;
- **logruis:** broadcasts vraten de log-limiet op, waardoor echte drops niet gelogd werden → eerst stil droppen;
- **incident:** `restart nftables` wiste de Docker-regels (`flush ruleset`) → een systemd-drop-in;
- de vaststelling dat alle school-VPN-gebruikers als 10.21.2.100 binnenkomen (NAT): een IP-filter is dus geen identiteit.

### 2.3 VPN (2026-12-03, 2026-12-07)

| Stap | Wat | Controle "klaar" |
|---|---|---|
| tailnet + policy | de standaard `* → *` vervangen, grants + `tests` (ADR-003) | de save lukt alleen met slagende tests |
| nodes | 3 nodes met een tag, `--accept-dns=false`, firewall 41641 + `tailscale0` | `tailscale status`: de servers zien elkaar niet |
| clients | de beheerderslaptop; de playtester als **uitgenodigd** lid, een tweede profiel | `tailscale switch --list` toont het juiste tailnet |
| tests | SSH via Tailscale (beheerder), 25565 (playtester), negatief in beide richtingen | VPN-02, SEC-02, MC-02 |
| padanalyse | `netcheck`, `tailscale ping` | DERP → direct, latency ± gehalveerd |
| zichtbaarheid | `tailscale status` op elke node | de zichtbaarheidsmatrix |

**Fouten en bijsturing:**
- de playtesterlogin kwam eerst in een **apart persoonlijk tailnet** terecht. Opgelost door opnieuw in te loggen in een privévenster en het juiste tailnet te kiezen;
- een placeholder-e-mail in de policytest → de save werd geweigerd (gewenst gedrag: zo is de testfunctie bewezen);
- de klonen hadden 1 vCPU → ontdekt bij de nulmeting vóór Minecraft.

### 2.4 Applicaties

| Dienst | Datum / wie | Kernkeuzes | Controle "klaar" |
|---|---|---|---|
| Minecraft | 2026-12-03 / Tibo | vaste image + versie, RCON expliciet uit, whitelist declaratief (ADR-009) | `server.properties`, `ss` (geen 25575), MC-01, persistentie (`down`/`up`) |
| Jellyfin | 2026-12-03 / Mathiss | `10.11.3`, media read-only, poort alleen op het labadres | `/health` 200 vanaf edge01, afspelen |
| uitnodigingspagina | 2026-12-03 / Mathiss (+ samen troubleshooting) | statische HTML/CSS, geen formulier | `curl` 200 |
| Authentik | ± 2026-12-04 → 06 (datums te bevestigen) / Mathiss | `2025.10.0`, de DB in een **internal** Docker-netwerk, geen DB-poort | alles healthy, geen 5432 op de host |
| adminapp | uiterlijk 2026-12-08 / Mathiss | een header lab dat de ontvangen identity-headers toont | 200 vanaf edge01 |
| wereldkaart | 2026-12-07 / Tibo | eenmalige BlueMap-render, statische nginx (ADR-010) | 16 MB, tegels gzip, `rstate`/`sql.php` 404 |

**Fouten en bijsturing:**
- **join gaf `Connection refused`:** de mapping naar 8080, terwijl nginx op 80 luisterde. Methodisch opgespoord: `ss` → `curl -v` → `docker ps`;
- **een dubbele sleutel in `compose.yml`:** door een niet-idempotente `sed` → `grep -n`, een back-up, de duplicaten weg. **Les:** idempotent werken + `docker compose config`;
- een placeholder (`JOUW_MC_NAAM`) letterlijk overgenomen → gezien met `cat .env` vóór het toepassen;
- BlueMap: de wereldstructuur van MC 26.x (`dimensions/minecraft/overworld`) geverifieerd in plaats van aangenomen.

### 2.5 Reverse proxy en DNS (2026-12-03 → 2026-12-08)

| Stap | Controle "klaar" |
|---|---|
| CoreDNS split-horizon | NXDOMAIN, NODATA, REFUSED, beide views |
| Tailscale Split DNS | `Resolve-DnsName` zonder `-Server` (DNS-01) |
| Traefik-basis (ADR-004) | de listeners alleen op de 3 bedoelde adressen; de logs zonder waarschuwingen |
| routes join, jellyfin, map, auth, admin | `curl` lab + Tailscale; een onbekende host → 404 |
| security headers | `curl -I` |
| dashboard | 8090 onbereikbaar; via een SSH-tunnel zichtbaar |
| `DOCKER-USER` game01 + media01 | backends False vanaf de laptop, 200 vanaf edge01, na een reboot |
| `ip_nonlocal_bind` | `tailscaled` gestopt → Traefik luistert toch → 200 na de start |

**Fouten en bijsturing:**
- **DNS:** de `hosts`-plugin → SERVFAIL. Met `template` → alles NXDOMAIN (de vaste pluginvolgorde). Uiteindelijk zonebestanden. Ontdekt dankzij een **regressietest**;
- **incident A (het token in de log):** zie [incident-report.md](../operations/incident-report.md);
- **het BlueMap-logo** voor een geweigerde gebruiker = de browsercache. **Les:** testen met de cache uit en alle privévensters gesloten.

### 2.6 Identity (2026-12-08)

| Stap | Controle "klaar" |
|---|---|
| route `auth.` | 302 naar de flow, een relatieve `Location` |
| enrollmentflow `pp-enrollment` (ADR-008) | IAM-03/04 |
| wachtwoordbeleid | een zwak wachtwoord geweigerd, een sterk aanvaard |
| goedkeuring + offboarding + audit | IAM-06 (de tijdlijn) |
| forward auth op de kaart (ADR-006) | MAP-01/02, IAM-02, FAIL-01 |
| admin + TOTP (ADR-007) | IAM-01 a–e |
| Jellyfin-OIDC (ADR-012) | JEL-01/02, VPN-01, IAM-05 |

**Fouten en bijsturing:**
- `authentik_host` van de outpost stond op het backend-IP → aangepast naar `http://auth.pixelpeak.test`;
- in de wizard waren eerst alle 11 promptvelden en 13 beleidsregels geselecteerd → teruggebracht tot 5 en 0;
- **een zwak wachtwoord aanvaard** → een wachtwoordbeleid toegevoegd, het testaccount verwijderd;
- **gedeeld `akadmin`** in de audit gezien → besproken; het team besliste het te behouden (ADR-011);
- de Jellyfin-container kende `auth.pixelpeak.test` niet → `extra_hosts`;
- de plugin-URL van een vermeende fork → 404. Overgestapt naar de oorspronkelijke bron, **na verificatie**;
- "Logging in…" bleef hangen → de console toonde X-Frame-Options DENY → SAMEORIGIN alleen voor Jellyfin;
- een tweede login vanuit de tegel → de start-URL naar `/sso/OID/start/authentik`.

### 2.7 Tests en integratie (2026-12-10)

- SEC-01, SEC-02, VPN-04, FAIL-01 (alle routes), IAM-06 (VPN + whitelist), PVE-01.
- **Incident B** (Authentik 503 na het roteren van het DB-wachtwoord): methodisch afgebakend van de client tot de database. Zie het [incidentrapport](../operations/incident-report.md) §B.
- Daarna de documentatie in de structuur van §9.

---

## 3. Belangrijkste ontwerpkeuzes (samenvatting)

| Keuze | Alternatief verworpen | Waarom | ADR |
|---|---|---|---|
| Full Clones uit één basis-VM | 3 × installeren, linked clones | identiek, de basis-VM is verwijderbaar | 001 |
| SSH met een wachtwoord, één account | alleen sleutels | vraag van de docent; compenserende maatregelen | 002 |
| nftables met een eigen tabel + `DOCKER-USER` | ufw, iptables, `flush ruleset` | Debian-standaard; Docker- en Tailscale-regels blijven | 003 |
| Tailscale-nodes met tags, minimale grants | een subnetrouter | §6.4, least privilege, geen laterale beweging | 004 |
| CoreDNS split-horizon met zonebestanden | de `hosts`-plugin | correcte DNS-semantiek | 005 |
| Traefik met de file provider, host-netwerk | Docker-labels + socket | geen root-equivalent, backends op andere VM's | 006 |
| access log zonder pad | volledige URL's | tokens in URL's (incident A) | 007 |
| OIDC voor Jellyfin, forward auth voor de rest | overal forward auth | Jellyfin heeft eigen gebruikers nodig | 008 |
| step-up TOTP alleen voor admin | MFA voor iedereen | proportioneel | 009 |
| pending als standaard bij enrollment | open registratie | registratie ≠ toelating | 010 |
| de whitelist declaratief, RCON uit | RCON-console | geen beheerkanaal, reproduceerbare offboarding | 011 |
| een statische kaart | een live renderer | RAM, aanvalsoppervlak | 012 |

---

## 4. Verwijzingen naar Git (commits, issues, tags)

> **In te vullen door het team** bij het committen. De commits gebeuren handmatig door het team zelf. Gebruik kleine, betekenisvolle commits en een tag per mijlpaal (§8).

| Mijlpaal / laag | Voorgestelde tag | Commit(s) | Issue(s) | Tests |
|---|---|---|---|---|
| VM- en netwerkbasis | `m2-vm-basis` | `<hash>` | – | PVE-01 (nulmeting), MGT-01 |
| beheer + baselinebeveiliging | `m4-baseline` | `<hash>` | `#<n>` nftables-incident | SEC (TCP/8000) |
| VPN-baseline + policy | `m5-vpn` | `<hash>` | – | VPN-02, SEC-02 |
| directe game access + Split DNS | `m6-game` | `<hash>` | – | MC-01, MC-02, DNS-01 |
| VPN-analyse | `m7-vpn-analyse` | `<hash>` | – | padanalyse, zichtbaarheid |
| diensten via de reverse proxy | `m8-proxy` | `<hash>` | `#<n>` het token in de log (incident A) | PRX-01..03, WEB-01/02, MAP-03 |
| centrale identiteit | `m9-identity` | `<hash>` | `#<n>` een zwak wachtwoord aanvaard; `#<n>` het gedeelde akadmin | IAM-03..06, JEL-01/02 |
| identity-aware toegang | `m10-forward-auth` | `<hash>` | `#<n>` SAMEORIGIN/Jellyfin | IAM-01/02, MAP-01/02, FAIL-01 |
| finale integratie | `m11-final` | `<hash>` | `#<n>` incident B (PG-wachtwoord) | alle |

---

## 5. Gebruikte bronnen

| Bron | Gebruikt voor |
|---|---|
| de cursus Enterprise Networking (Ch1 bewijs zonder ruis; Ch3 defense in depth, default deny, stateful filtering; Ch4 traceerbaarheid; Ch6 Tailscale-policy, tests, Split DNS; Ch10 netwerktoegang ≠ identiteit) | de ontwerpprincipes en de verantwoording |
| Debian-installatiehandleiding, `cdimage.debian.org` | de netinst-installatie |
| Docker Docs – *Install Docker Engine on Debian* | de reproduceerbare installatie (de officiële repo, GPG) |
| Docker Docs – *Packet filtering and firewalls* (`DOCKER-USER`) | waarom gepubliceerde poorten `pp_host` omzeilen; matchen op `--ctorigdstport` |
| Tailscale Docs – grants, tags, `tests`, Split DNS, `netcheck`/DERP, visibility | de policy, de padanalyse, de zichtbaarheid |
| CoreDNS Docs – `bind`, `file`, `plugin.cfg` (de volgorde van de plugins) | split-horizon; het verklaren van de NXDOMAIN-fout |
| Traefik v3 Docs – entrypoints, file provider, `forwardAuth`, access log `fields`, `aliasHeadersStrategy`, headers-middleware | de reverse-proxyconfiguratie en het incident |
| Authentik Docs – Traefik-integratie (forward auth single application), embedded outpost, invitation stage, password policy (HIBP/zxcvbn), authenticator validation stage, `/-/health/live|ready/` | identity, MFA, incident B |
| `9p4/jellyfin-plugin-sso` – README en manifest | het plugin + de compatibiliteit (`targetAbi 10.11.0.0`), de status "archived" |
| `itzg/docker-minecraft-server` – docs (`WHITELIST`, `EXISTING_WHITELIST_FILE`, `ENABLE_RCON`) | de Minecraft-configuratie |
| Mojang-versiemanifest (`launchermeta.mojang.com`) | de stabiele versie 26.3 |
| BlueMap-wiki – *External webserver (FILE storage)* | de nginx-config voor de statische kaart |
| Internet Archive – *Brementown Musicians* (publiek domein) | de legale testmedia |
| RFC 2606 (`.test` TLD) | testmailadressen die nooit bij een echt persoon terechtkomen |

---

## 6. Controles per laag: wanneer was een laag klaar?

| Laag | "Klaar" als … |
|---|---|
| VM | `nproc`, `free`, `df` in de VM = het plan; root vergrendeld; `ss` = alleen 22 |
| netwerk/beheer | SSH OK; root geweigerd **met de juiste reden** in de log; een testpoort dropped + gelogd; persistent na een reboot |
| Docker | `restart nftables` laat de Docker-tabellen staan; de container heeft internet |
| VPN | de policy-save met slagende tests; runtime positief + negatief per identiteit |
| DNS | beide views, NXDOMAIN/NODATA/REFUSED, Split DNS zonder `-Server` |
| reverse proxy | de listeners alleen op de bedoelde IP's; alle routes lab + Tailscale; een onbekende host 404; de backends False vanaf de laptop |
| identity | per dienst: anoniem 302, de juiste groep OK, de verkeerde groep geweigerd, spoofing 302, IdP weg → 5xx |
| geheel | de 28 tests in de [testmatrix](../testing/acceptance-tests.md) |

---

## 7. Reflectie: wat zouden we anders of beter doen?

1. **Persoonlijke accounts vanaf dag 1** (SSH, Authentik-beheer). Het gedeelde `student` en `akadmin` maken de audit zwakker. Achteraf is dat moeilijk te veranderen.
2. **Een logconfiguratie meteen testen met een echte gevoelige aanvraag.** Het tokenlek (incident A) was te vermijden geweest.
3. **Health checks op "ready"**, niet op "live" (incident B).
4. **Wijzigingen op een gedeelde omgeving aankondigen**, zeker tijdens tests. Incident B werd lastiger door gelijktijdig werk.
5. **Eén `compose.yml` per VM vanaf het begin** (media01 had aparte projecten met conflicterende namen → een orphan-waarschuwing).
6. **TLS inplannen** in plaats van "Disable HTTPS Discovery" en HTTP overal.
7. **Git vanaf week 1, met kleine commits en issues** in plaats van een werklog alleen. De traceerbaarheid zou sterker zijn.
8. **Positief:** de tests in de Tailscale-policy, de laag-per-laag troubleshooting en het consequent redigeren van secrets hebben meerdere fouten vroeg zichtbaar gemaakt.

---

## 8. Eindvraag (§15)

> *Waarom hebben de publieke uitnodigingspagina, Jellyfin, de groepsgebonden wereldkaart en Minecraft verschillende beveiligingslagen nodig, en hoe voorkomen jullie dat registratie, VPN-toegang, een reverse proxy of een geslaagde login onbedoeld te veel vertrouwen geeft?*

**Omdat ze iets anders beschermen en anders gebruikt worden:**

| Dienst | Wat staat er op het spel? | Passende lagen |
|---|---|---|
| uitnodigingspagina | niets gevoeligs: statische info, bewust zonder backendlogica | alleen Traefik + headers. Geen login, want die zou de beschikbaarheid verlagen zonder iets te beschermen. De **backend** blijft toch afgeschermd (alleen edge01) |
| Jellyfin | media + gebruikersaccounts + sessietokens | VPN/lab → Traefik → **OIDC** (Jellyfin heeft eigen gebruikers nodig) met een groepsbinding **en** plugin-Roles; geen directe 8096 |
| wereldkaart | groepsgebonden informatie; een statische app zonder eigen login | Traefik **forward auth** + `pp-map-viewers`; een backend die alleen edge01 aanvaardt; fail closed |
| Minecraft | geen HTTP, dus geen Traefik of Authentik mogelijk | een **netwerkregel** (Tailscale `group:minecraft`, de enige gebruikersregel) + **online-mode** + **whitelist**; RCON uit |

**Hoe we te veel vertrouwen voorkomen:**
- **Registratie ≠ toelating:**
  - alleen met een eenmalige, kortlevende uitnodiging;
  - elk nieuw account belandt in `pp-pending-players`, zonder één enkele binding;
  - toelating is een bewuste beheeractie, en die staat in de audit (IAM-03/05/06).
- **VPN ≠ toegang:**
  - de Tailscale-policy geeft iedereen alleen edge01:80/53;
  - SSH alleen aan IT, 25565 alleen aan `group:minecraft`;
  - geen subnetrouter, geen tag-naar-tag-verkeer;
  - wat je niet mag bereiken, zie je zelfs niet (SEC-02, VPN-03/04).
- **Reverse proxy ≠ bescherming op zich:**
  - Traefik is een doorgeefluik;
  - de backends aanvaarden **alleen** edge01 (`DOCKER-USER`), zodat niemand Traefik en Authentik kan omzeilen (PRX-02/03, MAP-03);
  - Traefik overschrijft identity- en forwardheaders, zodat spoofing niet werkt (IAM-02);
  - de logs bevatten geen tokens.
- **Een geslaagde login ≠ autorisatie:**
  - elke applicatie heeft een eigen groepsbinding met *Don't Pass*;
  - ingelogd zijn zonder de juiste groep = geweigerd (MAP-02, JEL-02, IAM-01a);
  - voor beheer volgt bovendien een **tweede factor** (TOTP, `seconds=0`).
- **Fail closed:** valt de IdP weg, dan gaat er niets open (FAIL-01, en incident B in het echt). Alleen de publieke pagina blijft beschikbaar.
- **Gescheiden intrekking:** offboarding trekt de Authentik-, Tailscale- en whitelistrechten **apart** in. Eén vergeten laag opent dus niet alles (IAM-06).
