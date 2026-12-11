# Identity-accessmatrix: wie mag wat, en wie beslist dat? (§6.6, §6.8–6.10)

> **Drie soorten identiteit, drie beslissers:**
> 1. **Tailscale-identiteit** → netwerkbereik (Tailscale-policy);
> 2. **Authentik-identiteit** → webapplicaties (groepsbindingen, OIDC, forward auth, TOTP);
> 3. **Minecraft-account** → spel (online-mode + whitelist).
>
> Ze worden **apart** toegekend en apart ingetrokken. Een Authentik-groep geeft **nooit** Minecraft-netwerktoegang (§6.6, stap 6).

---

## 1. Authentik-groepen

| Groep | Doel | Wie kent toe | Geeft toegang tot |
|---|---|---|---|
| `pp-pending-players` | nieuw ingeschreven kandidaat, **zonder** servicerechten | automatisch (de user write stage van `pp-enrollment`) | niets (een lege bibliotheek) |
| `pp-playtesters` | goedgekeurde Minecraft-playtester | IT, na controle | **geen** webdienst. Het label voor de Minecraft-goedkeuring; het echte spelrecht zit in Tailscale + de whitelist |
| `pp-map-viewers` | mag de wereldkaart zien | IT | `map.pixelpeak.test` |
| `pp-media-users` | Jellyfin-gebruiker | IT | `jellyfin.pixelpeak.test` (één bibliotheek) |
| `pp-it-admins` | beheerder | IT | `admin.pixelpeak.test` (+ TOTP) |

Eén gebruiker mag meerdere goedgekeurde groepen combineren. De tests bewijzen dat `pp-playtesters` **op zichzelf** geen kaart- of Jellyfin-toegang geeft (JEL-02, VPN-04).

---

## 2. Matrix: groep × dienst

| Dienst ↓ / groep → | pending | playtesters | map-viewers | media-users | it-admins | anoniem |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| `join.pixelpeak.test` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Authentik-login / gebruikersinterface | ✅ (leeg) | ✅ | ✅ | ✅ | ✅ | login |
| Authentik-beheer `/if/admin/` | ⛔ | ⛔ | ⛔ | ⛔ | ⛔² | ⛔ |
| `jellyfin.pixelpeak.test` | ⛔ | ⛔ | ⛔ | ✅ | ⛔¹ | → login |
| `map.pixelpeak.test` | ⛔ | ⛔ | ✅ | ⛔ | ⛔¹ | → login |
| `admin.pixelpeak.test` | ⛔ | ⛔ | ⛔ | ⛔ | ✅ + TOTP | → login |
| Minecraft (via Tailscale) | ⛔ | ⛔³ | ⛔ | ⛔ | ⛔ | ⛔ |

1. §6.10 laat toe om `pp-it-admins` ook op de kaart toe te laten "indien gemotiveerd". Wij doen dat **niet**: least privilege. Een beheerder die de kaart nodig heeft, krijgt expliciet `pp-map-viewers`.
2. Authentik-beheer is gekoppeld aan de Authentik-superuser/admin-groep, **niet** aan `pp-it-admins`. Zie de opmerking over `akadmin` in §5.
3. Minecraft-toegang komt **niet** uit Authentik, maar uit `group:minecraft` (Tailscale) + de whitelist. `pp-playtesters` is de administratieve goedkeuring die IT als aanleiding neemt om die twee aparte rechten toe te kennen.

---

## 3. Waar wordt elke beslissing afgedwongen?

| Dienst | Mechanisme | Object in Authentik | Groepscontrole | Extra controle | Fail-gedrag |
|---|---|---|---|---|---|
| Jellyfin | **OIDC** (authorization code flow, vertrouwelijke client) | app `pp-jellyfin`, provider `pp-jellyfin-provider` | binding `pp-media-users` | plugin: **Roles** = `pp-media-users`, Role Claim `groups`, Admin Roles leeg, één bibliotheek | nieuwe login → 500; een bestaande sessie blijft |
| Kaart | **forward auth** (single application, embedded outpost) | app `pp-map`, provider `pp-map-provider` | binding `pp-map-viewers`, failure result *Don't Pass* | `DOCKER-USER` op game01 (alleen .191) | 500, niets doorgestuurd |
| Adminapp | **forward auth** + step-up MFA | app `pp-admin`, provider `pp-admin-provider`, flow `pp-admin-authorization` | binding `pp-it-admins` (vóór de flow) | TOTP-stage `pp-admin-totp-validate` (`seconds=0`), sessie `hours=1`, `DOCKER-USER` op media01 | 500 |
| Uitnodigingspagina | geen | – | – | statisch, geen backendlogica | blijft 200 |
| Minecraft | geen Authentik | – | – | Tailscale `group:minecraft` + `online-mode` + whitelist | onafhankelijk van Authentik |

### 3.1 Waarom OIDC voor Jellyfin en forward auth voor de rest?

| | OIDC (Jellyfin) | Forward auth (kaart, admin) |
|---|---|---|
| Wie praat met Authentik? | **de applicatie zelf** (het plugin), server-naar-server | **Traefik** vraagt het aan de outpost, vóór elke request |
| Wat weet de app? | een ondertekend ID-token met claims (`groups`) → een eigen gebruiker, rechten, kijkgeschiedenis | alleen de headers die Traefik doorgeeft (`X-authentik-*`) |
| Wanneer gebruiken? | de app heeft een eigen gebruikersmodel | de app heeft geen login (statische kaart, kleine adminapp) |
| Outpost nodig? | nee | ja (de embedded outpost op media01:9000) |

---

## 4. Testidentiteiten (§6.6: minstens vijf)

| Account | Groepen | Bewijst (test-ID) | Opruimen na de opdracht |
|---|---|---|---|
| `test-pending` | `pp-pending-players` | IAM-05 | verwijderen |
| `test-playtester` | `pp-playtesters` | JEL-02, VPN-04, SEC-02 | verwijderen |
| `test-media` | `pp-media-users` | JEL-01, VPN-01, MAP-02b, IAM-01a | verwijderen (+ de Jellyfin-gebruiker) |
| `test-map` | `pp-map-viewers` | JEL-02 | verwijderen |
| `test-it` | `pp-it-admins` | IAM-01 | **eerst het TOTP-apparaat verwijderen** (het geheim staat op de telefoon van Tibo), daarna het account |
| `kanidaat-test-02` | via de uitnodiging: pending → `pp-map-viewers` → gedeactiveerd → (tijdelijk heractiveerd voor MAP-01) | IAM-03, IAM-06, MAP-01 | deactiveren / verwijderen |

De wachtwoorden van de testaccounts staan nergens in de repo of de chat. Ze zijn mondeling of persoonlijk doorgegeven.

---

## 5. Beheer- en noodaccounts

| Account | Waar | Doel | Risico / maatregel |
|---|---|---|---|
| `akadmin` | Authentik | bootstrap-superuser, **gedeeld** door beide teamleden | **een aanvaard risico (teambeslissing 2026-12-08)**: de audit toont het account, niet de persoon. Maatregelen: een sterk, uniek wachtwoord; het client-IP in de audit onderscheidt de beheerders (Tibo via Tailscale 100.94.52.111, de teammate via het school-VPN 10.21.2.100); de werklog vermeldt wie wat deed. Zie R-04 |
| `root` | Jellyfin (lokaal) | **break-glass** als Authentik onbeschikbaar is | één account, een sterk wachtwoord, niet voor dagelijks gebruik. Het wachtwoord is niet gedocumenteerd. Lockout-instelling nog te controleren (R-08) |
| `student` | Linux (alle VM's) | SSH-beheer, sudo | gedeeld account met een wachtwoord (ADR-002, R-05). `AllowUsers`, `MaxAuthTries 3`, root vergrendeld |

**Lokale Jellyfin-accounts:** alleen `root` en de SSO-gebruiker `test-media`. SSO-gebruikers krijgen van het plugin een onbekend, willekeurig wachtwoord en kunnen dus alleen via SSO binnen. Elk extra lokaal account zou een weg rond Authentik zijn.

---

## 6. Identity-headers (forward auth)

| Header | Bron | Wat de adminapp toont (IAM-01) |
|---|---|---|
| `X-authentik-username` | Authentik → Traefik (`authResponseHeaders`) | `test-it` |
| `X-authentik-groups` | idem | `pp-it-admins` |
| `X-authentik-email`, `-name` | idem | leeg (niet ingevuld bij het testaccount) |
| `X-authentik-uid` | idem | `<hash>` |

**Vertrouwensgrens:** de backend vertrouwt deze headers **alleen omdat** ze onbereikbaar is voor clients:
- `DOCKER-USER`: alleen bron 10.20.27.191;
- Traefik overschrijft gelijknamige clientheaders;
- `aliasHeadersStrategy: delete` verwijdert `_`-varianten.

Een spoofingpoging geeft 302 (IAM-02).

---

## 7. Gerelateerde documenten

- De lifecycle en de audit per overgang: [enrollment-lifecycle.md](enrollment-lifecycle.md)
- Netwerkbereik per Tailscale-identiteit: [tailscale-policy.md](tailscale-policy.md) §2.2
- Testbewijs: [acceptance-tests.md](../testing/acceptance-tests.md)
