# Risicoregister – resterende risico's

> **Schaal:** Kans (K) en Impact (I) van 1 (laag) tot 3 (hoog). **Score = K × I** (1–9). ≥ 6 = hoog, 3–4 = middel, ≤ 2 = laag.
> **Status:** *aanvaard* (bewuste keuze, met motivatie), *beperkt* (maatregel actief, restrisico blijft), *open* (maatregel gepland).

---

## 1. Overzicht

| ID | Risico | K | I | Score | Status | Eigenaar |
|---|---|:-:|:-:|:-:|---|---|
| R-01 | eerder in een chat gedeelde secrets (Authentik secret key, PG-wachtwoord) | 1 | 3 | 3 | beperkt: PG-wachtwoord en `AUTHENTIK_SECRET_KEY` geroteerd (2026-12-10). Oude waarden uit docs/Git-historiek houden | teammate |
| R-02 | het SSO-plugin van Jellyfin is gearchiveerd (geen beveiligingsupdates) | 2 | 3 | **6** | aanvaard (lab) | team |
| R-03 | Authentik `trusted_proxy_cidrs` vertrouwt heel 10.0.0.0/8 | 1 | 2 | 2 | **opgelost**: `AUTHENTIK_LISTEN__TRUSTED_PROXY_CIDRS=10.20.27.191/32` (2026-12-10) | teammate |
| R-04 | gedeeld beheeraccount `akadmin` in Authentik | 2 | 2 | 4 | **aanvaard** (teambeslissing) | team |
| R-05 | SSH met een wachtwoord en een gedeeld account `student` (geen sleutels) | 2 | 3 | **6** | **aanvaard** (ADR-002) | team |
| R-06 | geen TLS: HTTP en OIDC-token-uitwisseling onversleuteld op het labsegment | 2 | 3 | **6** | aanvaard (lab) | team |
| R-07 | HIBP vereist uitgaand internet vanaf media01 | 2 | 1 | 2 | aanvaard | team |
| R-08 | Jellyfin-break-glass `root`: lockout staat op `-1` (onbeperkt raden) | 1 | 3 | 3 | open | teammate |
| R-09 | een bestaande Jellyfin-sessie blijft werken na deactivering in Authentik | 2 | 2 | 4 | beperkt (procedure) | team |
| R-10 | Traefik-healthcheck `auth` op `live` in plaats van `ready` | 2 | 1 | 2 | open | Tibo |
| R-11 | één Traefik/edge01 = single point of failure voor alle webdiensten | 1 | 3 | 3 | aanvaard (scope) | team |
| R-12 | Traefik-geheugen 170/256 MiB (66 %) tijdens het streamen → OOM-kill = alle webroutes weg | 2 | 3 | **6** | open | Tibo |
| R-13 | afhankelijkheid van de Tailscale-coördinatieserver voor externe toegang | 1 | 2 | 2 | aanvaard | team |
| R-14 | propagatievertraging van de Tailscale-policy bij offboarding (enkele seconden) | 2 | 1 | 2 | aanvaard | team |
| R-15 | Jellyfin "Known proxies" nog niet ingesteld (verkeerd client-IP in de logs en LAN-detectie) | 3 | 1 | 3 | **opgelost**: Known proxies = 10.20.27.191 (2026-12-10) | teammate |
| R-16 | gelijktijdige wijzigingen op de gedeelde omgeving (zie incident B) | 2 | 2 | 4 | beperkt (afspraak) | team |
| R-17 | geneste virtualisatie met weinig CPU (Minecraft `Can't keep up` bij het genereren van chunks) | 2 | 1 | 2 | aanvaard | team |
| R-18 | testaccounts en een TOTP-apparaat blijven na de opdracht bestaan | 2 | 2 | 4 | open (opruimplan) | Tibo |
| R-19 | weinig vrije opslag op de Proxmox-host (± 17 GB vrij, minimum 15 GB) | 2 | 2 | 4 | beperkt | team |
| R-20 | het school-VPN maskeert alle gebruikers als 10.21.2.100 → IP-filter ≠ identiteit | 3 | 1 | 3 | aanvaard (ontwerp) | team |
| R-21 | `nginx:1.29-alpine` (uitnodigingspagina) is een rollende tag | 1 | 1 | 1 | **opgelost**: vastgepind op een digest (2026-12-10) | teammate |
| R-22 | poort 9443 (Authentik HTTPS) gepubliceerd maar ongebruikt | 1 | 1 | 1 | **opgelost**: publicatie verwijderd (2026-12-10) | teammate |
| R-23 | bij IdP-uitval kan niemand nieuw inloggen (beschikbaarheid) | 1 | 2 | 2 | **aanvaard** (fail closed) | team |

---

## 2. Detail per risico

### R-01 – gedeelde secrets
- **Beschrijving:** tijdens de opbouw zijn de Authentik secret key en het PG-wachtwoord in een chat gedeeld.
- **Maatregel (2026-12-10, Mathiss):** het PG-wachtwoord en `AUTHENTIK_SECRET_KEY` zijn geroteerd. De eerste poging veroorzaakte incident B (zie de volgorde in het runbook §8.1). Beide `.env`-bestanden staan op `chmod 600`. De nieuwe sleutel maakte alle actieve sessies ongeldig; opnieuw aanmelden werkte.
- **Nog te doen:** oude waarden uit documenten verwijderen voor de indiening. Wat al gepusht is, blijft in de Git-historiek staan, maar is door de rotatie waardeloos.
- **Restrisico na de maatregel:** laag.

### R-02 – gearchiveerd SSO-plugin
- **Beschrijving:** `9p4/jellyfin-plugin-sso` 4.0.0.4 is gearchiveerd sinds 2026-05-12 en "alpha software". Het is code van een derde partij die in het Jellyfin-proces draait.
- **Maatregel (lab):**
  - een vaste versie;
  - Jellyfin alleen via Traefik;
  - toegang alleen voor `pp-media-users`;
  - een strikte redirect-URI;
  - Roles in het plugin als tweede controle.
- **Productie:** een onderhouden fork of een native OIDC-oplossing; eventueel forward auth vóór Jellyfin.

### R-04 – gedeeld `akadmin`
- **Beslissing van het team (2026-12-08):** het gedeelde account blijft.
- **Gevolg:** de audit identificeert het account, niet de persoon. Dat wijkt af van §6.4.
- **Compenserend:**
  - een sterk, uniek wachtwoord;
  - het client-IP in de audit (Tibo 100.94.52.111 via Tailscale, de teammate 10.21.2.100);
  - de werklog met de naam van wie wat deed.
- **Productie:** persoonlijke admin-accounts met MFA; `akadmin` alleen als break-glass.

### R-05 – SSH met een wachtwoord en een gedeeld account
- **Beslissing (2026-12-01/02, ADR-002):** de docent wil met een wachtwoord inloggen, en het team gebruikt één account `student`.
- **Compenserend:**
  - `PermitRootLogin no`, `AllowUsers student`, `MaxAuthTries 3`, `LoginGraceTime 30`;
  - SSH alleen vanaf 10.20.0.0/15 en `tailscale0` (`group:it-admins`);
  - een sterk wachtwoord, niet in Git.
- **Bewezen:** VPN-04 (een onbekend account → `Too many authentication failures`).
- **Productie:** persoonlijke accounts, alleen sleutels (`PasswordAuthentication no`), eventueel MFA/SSH-CA.

### R-06 – geen TLS
- **Beschrijving:** alle webverkeer is HTTP. Het plugin staat op "Disable OpenID HTTPS Discovery". Cookies en de OIDC-token-uitwisseling gaan in klare tekst over het lab (via Tailscale wel WireGuard-versleuteld tot edge01).
- **Productie / bonus:** een interne CA of ACME, HTTPS-entrypoints, HSTS, HTTPS-discovery aan.

### R-08 – break-glass `root` in Jellyfin
- Het account is noodzakelijk: zonder lokaal account is Jellyfin onbeheerbaar als Authentik uitvalt.
- **Maatregel:** de lockout op een eindige waarde zetten (bv. de standaard), een sterk wachtwoord bewaard buiten Git, en `root` niet dagelijks gebruiken.

### R-09 – een Jellyfin-sessie overleeft de deactivering
- OIDC geeft Jellyfin een **eigen** sessie. Een deactivering in Authentik blokkeert alleen **nieuwe** logins.
- **Maatregel:** de offboardingchecklist bevat "Jellyfin → Devices verwijderen / de gebruiker uitschakelen". Zie [enrollment-lifecycle.md](../access/enrollment-lifecycle.md) §4.

### R-10 – live vs. ready
- Traefik controleert `auth` op `/-/health/live/`. Bij een DB-probleem blijft dat groen, terwijl Authentik onbruikbaar is (incident B).
- **Maatregel:** `healthCheck.path: /-/health/ready/`.

### R-12 – Traefik-geheugen
- 170/256 MiB tijdens één stream (PVE-01). Bij een OOM-kill vallen alle webroutes weg.
- **Maatregel:** de `mem_limit` verhogen naar 384 MiB. edge01 heeft 1075 MiB beschikbaar.

### R-14 – propagatievertraging
- Na een policy-save gelden de oude rechten nog enkele seconden (IAM-06: de eerste test was nog True).
- **Aanvaard.** De whitelist is een tweede laag die onmiddellijk werkt.

### R-20 – NAT van het school-VPN
- Alle NetBird-gebruikers verschijnen als 10.21.2.100. Een IP-filter op het labpad kan "ons team" dus niet van andere studenten onderscheiden.
- **Ontwerpgevolg:** identiteit komt van Tailscale, Authentik en sshd, niet van bron-IP's.

### R-23 – fail closed
- **Bewuste afweging:** bij uitval van de IdP gaat vertrouwelijkheid boven beschikbaarheid.
- De publieke pagina en Minecraft blijven werken, net als bestaande Jellyfin-sessies.
- Noodtoegang tot Jellyfin via `root`.

---

## 3. Productieverbetervoorstellen (top 5)

1. **TLS overal** (interne CA/ACME) + HTTPS-discovery voor OIDC (R-06).
2. **Persoonlijke accounts + sleutels/MFA** voor SSH en Authentik-beheer (R-04, R-05).
3. **Redundantie:** een tweede edge-node of minstens een `restart` + monitoring op Traefik, en een hogere geheugenlimiet (R-11, R-12).
4. **Monitoring en alerting** op CPU, RAM en disk per VM/container, Authentik `ready` en de Traefik-health (§13, bonus).
5. **Een onderhouden OIDC-integratie** voor Jellyfin (R-02).
