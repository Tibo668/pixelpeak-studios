# Enrollment en lifecycle van een playtester (§6.6)

> **Principe:** registratie ≠ toelating. Een nieuw account krijgt **niets**, tot een IT-beheerder bewust de nodige groep(en) toekent. VPN-toegang en de Minecraft-whitelist zijn **aparte** rechten, die apart worden toegekend en ingetrokken.
> **Geen secrets:** uitnodigingslinks (met `itoken`) worden als geheim behandeld. Ze staan niet in de chat, op screenshots, in Git of op de publieke pagina.

---

## 1. De toestandsketen

```mermaid
stateDiagram-v2
    [*] --> Uitgenodigd: IT maakt een uitnodiging
    Uitgenodigd --> Pending: kandidaat registreert
    Uitgenodigd --> [*]: verlopen of ingetrokken
    Pending --> Goedgekeurd: IT kent een groep toe
    Pending --> Gedeactiveerd: IT weigert
    Goedgekeurd --> Gedeactiveerd: offboarding
    Gedeactiveerd --> Goedgekeurd: heractivering
    Gedeactiveerd --> [*]: account verwijderd
```

```text
uitgenodigd -> pending -> goedgekeurde groep(en) -> gedeactiveerd
```

---

## 2. Per overgang: wie, welk audit-event, welke toegang

| Overgang | Wie voert uit | Hoe (concreet) | Verwacht audit-event (Authentik → Gebeurtenissen → Logs) | Toegang **vóór** | Toegang **na** | Test |
|---|---|---|---|---|---|---|
| **— → uitgenodigd** | IT-beheerder | Directory → Uitnodigingen → nieuw: flow `pp-enrollment`, **eenmalig gebruik aan**, vervaldatum ≤ 1 dag. De link persoonlijk bezorgen, niet via de publieke pagina | `Model created` (invitation) | niets | kan **één keer** registreren | IAM-03 |
| **uitgenodigd → pending** | de kandidaat zelf (anoniem) | link openen → formulier (gebruikersnaam, naam, e-mail, wachtwoord 2×) → `pp-password-policy` controleert → de user write zet het account in `pp-pending-players` → automatisch ingelogd | `Model created` (user, *Authenticated as Anonymous user*), `User was written to`, `Login` | niets | Authentik-login, maar **een lege bibliotheek**: geen Jellyfin, kaart, admin of Minecraft. De uitnodiging is verbruikt | IAM-03, IAM-05 |
| **pending → goedgekeurd** | IT-beheerder | Directory → Gebruikers → *gebruiker* → Groepen: + de nodige groep (bv. `pp-map-viewers`), − `pp-pending-players`. **Voor Minecraft apart:** Tailscale `group:minecraft` + `MC_WHITELIST` in `.env` op game01 + `docker compose up -d` | `Model updated` op de **groep** (`POST …/groups/<id>/add_user/`), uitgevoerd door de beheerder | niets | alleen de toegekende dienst(en) | IAM-06, MAP-01 |
| **goedgekeurd → gedeactiveerd** (offboarding) | IT-beheerder | (1) Authentik: gebruiker **deactiveren** (en de groepen verwijderen); (2) Tailscale: uit `group:minecraft` (+ de policytest aanpassen, in één save); (3) game01: uit `MC_WHITELIST` + `up -d`; (4) de sessies controleren | `Model updated` (user, `is_active` → false). Een volgende poging: **`Failed login`** | de toegekende diensten | **niets**: een lopende Authentik-sessie stopt bij de volgende request; de login geeft "ongeldig wachtwoord"; Tailscale 25565 → False; `whitelist.json` → `[]` | IAM-06 |

### 2.1 Audit-bewijs van één volledige levensloop (`kanidaat-test-02`, 2026-12-08)

| Tijd | Event | Uitgevoerd als | Overgang |
|---|---|---|---|
| 20:49:20 | `Model created` / `User was written to` / `Login` | Anonymous → `kanidaat-test-02` | uitgenodigd → pending |
| 20:52:26 | `Model updated`: group `pp-map-viewers`, `add_user` | `akadmin` | pending → goedgekeurd |
| 20:52:33 | `Model updated` (uit `pp-pending-players`) | `akadmin` | – |
| 20:57:08 | `Login` | `kanidaat-test-02` | (een lopende sessie voor de test) |
| 20:57:46 | `Model updated` (deactivering) | `akadmin` | goedgekeurd → gedeactiveerd |
| 20:58:03 | **`Failed login`** | `kanidaat-test-02` | bewijs: geweigerd |

Alle events kwamen van client-IP 100.94.52.111 (de beheerderslaptop via Tailscale). Authentik neemt het echte client-IP over uit `X-Forwarded-For` van Traefik.

### 2.2 Beperkingen van de audit (eerlijk vermeld)

- **Een groepswijziging wordt gelogd op de groep**, niet op de gebruiker. Het event bevat `add_user`, maar **niet welke gebruiker**. De koppeling maak je via het tijdstip en het tabblad *Groepen* van de gebruiker. Zoek daarom op de **groepsnaam**.
- **Gedeeld `akadmin`:** het event toont het account, niet de persoon (R-04, een aanvaard risico). Het client-IP en de werklog vullen dat aan.
- **Tailscale en de whitelist** staan niet in de Authentik-audit:
  - Tailscale → *Configuration audit log* in de console;
  - de whitelist → `docker compose logs minecraft` + de wijzigingsnotitie in de werklog.

---

## 3. De enrollmentflow `pp-enrollment` (opbouw)

De flow is **manueel opgebouwd**: in Authentik 2025.10 stond het voorbeeld "invitation enrollment" niet als blueprint. Zo is elke stap bewust gekozen.

| Eigenschap | Waarde | Waarom |
|---|---|---|
| slug | `pp-enrollment` | – |
| aanduiding | Inschrijving (enrollment) | – |
| authenticatie | **Require no authentication** | een ingelogde gebruiker kan geen tweede account maken |

| Volgorde | Stage | Type | Kerninstelling | Waarom |
|---|---|---|---|---|
| 10 | `pp-enrollment-invitation` | Invitation | **Doorgaan zonder uitnodiging: UIT** | zonder geldige, niet-verlopen, niet-gebruikte uitnodiging stopt de flow (IAM-04) |
| 20 | `pp-enrollment-prompt` | Prompt | velden `username`, `name`, `email`, `password`, `password_repeat`; validatiebeleid **`pp-password-policy`** | alleen de nodige velden. Het beleid geldt vóór het account bestaat |
| 30 | `pp-enrollment-user-write` | User write | altijd een nieuwe gebruiker, actief, type Intern, **groep `pp-pending-players`** | elk nieuw account komt automatisch en uitsluitend in pending (IAM-03/05) |
| 40 | `pp-enrollment-login` | User login | standaard | de kandidaat is ingelogd, maar ziet niets |

```mermaid
flowchart LR
    J["join.pixelpeak.test<br/>'Ik heb een uitnodiging'"] --> I{"pp-enrollment-invitation<br/>geldige itoken?"}
    I -- "nee / verlopen / gebruikt" --> X["'Ongeldige uitnodiging'<br/>(IAM-04)"]
    I -- ja --> P["pp-enrollment-prompt<br/>formulier"]
    P --> PW{"pp-password-policy<br/>≥12, HIBP, zxcvbn≥2"}
    PW -- zwak --> P
    PW -- OK --> W["pp-enrollment-user-write<br/>→ pp-pending-players"]
    W --> L["pp-enrollment-login"] --> E["'Geen beschikbare toepassingen'"]
```

### 3.1 Wachtwoordbeleid `pp-password-policy`

| Controle | Waarde | Waarom |
|---|---|---|
| minimale lengte | 12 | een begrijpbare ondergrens |
| HaveIBeenPwned | aan, toegestaan aantal 0 | weigert wachtwoorden uit bekende datalekken. **k-anonymity:** alleen de eerste 5 tekens van de SHA-1-hash gaan naar de API |
| zxcvbn | drempel 2 | weigert voorspelbare wachtwoorden (bv. gelijk aan de gebruikersnaam), ook als ze lang zijn |
| foutmelding | "Wachtwoord te zwak: minstens 12 tekens en niet eenvoudig te raden." | duidelijk, zonder te verklappen welke controle faalde |

**Aanleiding:** zonder beleid werd een wachtwoord gelijk aan de gebruikersnaam aanvaard (een bevinding van 2026-12-08). Dat account (`kanidaat01`) is daarna verwijderd. Het nadeel van HIBP: media01 heeft uitgaand internet nodig (R-07).

---

## 4. Sessies onderzoeken bij offboarding

| Sessie | Gedrag na deactivering in Authentik | Bewijs |
|---|---|---|
| Authentik-sessie (gebruikersinterface) | **meteen ongeldig**: Authentik controleert `is_active` bij elke request. F5 → loginscherm | IAM-06 (2026-12-08) |
| forward-auth-sessie (kaart, admin) | de outpost valideert bij Authentik. Een gedeactiveerde gebruiker krijgt geen nieuwe autorisatie. De admin-sessie is bovendien maar `hours=1` geldig | (zelfde mechanisme) |
| Jellyfin-sessie (OIDC) | Jellyfin heeft na de login een **eigen** token. Een bestaande Jellyfin-sessie blijft dus werken tot dat token vervalt; een **nieuwe** login via SSO lukt niet meer | ⏳ apart te tonen (zie JEL-01 in de testmatrix). Maatregel: bij offboarding in Jellyfin → Dashboard → **Devices** de toestellen van de gebruiker verwijderen of de gebruiker uitschakelen (R-09) |
| Minecraft | de whitelist wordt gesynchroniseerd (`EXISTING_WHITELIST_FILE=SYNCHRONIZE`) + `ENFORCE_WHITELIST` → een online speler wordt bij `up -d` gekickt | IAM-06 deel B |
| Tailscale | na de propagatie (enkele seconden) wordt 25565 geweigerd en game01 onzichtbaar | IAM-06 deel B |

**Volgorde van offboarding (aanbevolen):**
1. de netwerkrechten (Tailscale-groep);
2. de applicatierechten (Authentik: deactiveren);
3. het spelrecht (whitelist);
4. de sessies controleren en opruimen (de Jellyfin-devices);
5. documenteren (werklog + issue).

---

## 5. Checklist voor de beheerder

**Goedkeuren van `<kandidaat>`:**
- [ ] de aanvraag gecontroleerd (wie is het, voor welke dienst?)
- [ ] Authentik: + de nodige groep(en), − `pp-pending-players`
- [ ] *(alleen Minecraft)* Tailscale: de login van de kandidaat in `group:minecraft` (en eventueel een policytest)
- [ ] *(alleen Minecraft)* game01: de naam in `MC_WHITELIST` (`.env`, chmod 600) → `sudo docker compose up -d`
- [ ] een werklogregel: datum, wie, welke rechten

**Offboarden van `<gebruiker>`:**
- [ ] Tailscale: uit `group:minecraft` (de test in dezelfde save aanpassen)
- [ ] Authentik: deactiveren + de groepen verwijderen
- [ ] game01: uit `MC_WHITELIST` → `up -d` → `whitelist.json` controleren
- [ ] Jellyfin: Devices van de gebruiker verwijderen / de gebruiker uitschakelen
- [ ] testen: login geweigerd, 25565 False, `whitelist.json` zonder de speler
- [ ] een werklogregel
