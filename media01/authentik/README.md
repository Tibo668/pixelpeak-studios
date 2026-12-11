# media01 – Authentik (identity provider)

Authentik is de centrale login voor de webdiensten van PixelPeak. De configuratie zit grotendeels **in de database**, niet in bestanden. Ze is manueel opgebouwd via de webinterface (geen blueprints). Dit bestand beschrijft daarom alle objecten, zodat de opbouw reproduceerbaar is.

- Live pad op de VM: `/srv/pixelpeak/authentik/`
- Stapsgewijze opbouw: [installation-runbook §8 en §11](../../docs/operations/installation-runbook.md)
- Wie mag wat: [identity-access-matrix.md](../../docs/access/identity-access-matrix.md)
- Enrollment en offboarding: [enrollment-lifecycle.md](../../docs/access/enrollment-lifecycle.md)

---

## 1. Containers

| Container | Image | Netwerk | Poort |
|---|---|---|---|
| server | `ghcr.io/goauthentik/server:2025.10.0` | `authentik-db`, `authentik-app`, `authentik-outpost` | `10.20.27.192:9000:9000` (alleen edge01 via `DOCKER-USER`) |
| worker | `ghcr.io/goauthentik/server:2025.10.0` (zelfde versie als de server) | `authentik-db` + intern | geen |
| postgresql | `postgres:17-alpine` | `authentik-db` (**internal**) | geen |
| redis | `redis:7-alpine` | alleen het interne Docker-netwerk van Authentik | geen |

Belangrijke instellingen:
- `AUTHENTIK_LISTEN__TRUSTED_PROXY_CIDRS=10.20.27.191/32`: alleen edge01 (Traefik) mag `X-Forwarded-For` zetten. Zo ziet de audit het echte client-IP.
- Poort 9443 (HTTPS) is **niet** gepubliceerd.

### Geheimen (alleen in `.env`, chmod 600, nooit in Git)

| Variabele | Hoe aanmaken |
|---|---|
| `PG_PASS` | `openssl rand -base64 36 \| tr -d '\n'` |
| `AUTHENTIK_SECRET_KEY` | `openssl rand -base64 60 \| tr -d '\n'` |

⚠️ `POSTGRES_PASSWORD` wordt alleen gebruikt bij de **eerste** start van de database. Een wachtwoord later wijzigen gebeurt in de database zelf (`\password authentik`), zie runbook §8.1 en incident B.

---

## 2. Groepen

| Groep | Geeft toegang tot |
|---|---|
| `pp-pending-players` | niets (nieuw account, nog niet goedgekeurd) |
| `pp-playtesters` | geen webdienst (administratief label voor Minecraft-goedkeuring) |
| `pp-map-viewers` | `map.pixelpeak.test` |
| `pp-media-users` | `jellyfin.pixelpeak.test` |
| `pp-it-admins` | `admin.pixelpeak.test` (+ TOTP) |

---

## 3. Applicaties en providers

| Applicatie | Provider | Type | Binding (groep) | Kerninstellingen |
|---|---|---|---|---|
| `pp-jellyfin` | `pp-jellyfin-provider` | OAuth2/OIDC, **vertrouwelijke** client | `pp-media-users` | redirect URI **Strict** `http://jellyfin.pixelpeak.test/sso/OID/redirect/authentik`; scopes `openid email profile`; start-URL `http://jellyfin.pixelpeak.test/sso/OID/start/authentik` |
| `pp-map` | `pp-map-provider` | Proxy, **forward auth (single application)** | `pp-map-viewers`, failure result *Don't Pass* | external host `http://map.pixelpeak.test` |
| `pp-admin` | `pp-admin-provider` | Proxy, **forward auth (single application)** | `pp-it-admins` | external host `http://admin.pixelpeak.test`; autorisatieflow `pp-admin-authorization`; token `hours=1` |

Client-ID en client secret van `pp-jellyfin-provider` staan **niet** in de repo.

**Outpost:** de **embedded outpost** (in de server-container), met `authentik_host = http://auth.pixelpeak.test`. `pp-map` en `pp-admin` zijn eraan toegevoegd. Traefik op edge01 stuurt elke request voor kaart en admin eerst naar `http://10.20.27.192:9000/outpost.goauthentik.io/auth/traefik` (zie `edge01/traefik/dynamic/authentik.yml`).

---

## 4. Flows en stages

### 4.1 `pp-enrollment` (inschrijving met uitnodiging)

Flow-instelling: *Require no authentication*.

| Volgorde | Stage | Type | Kerninstelling |
|---|---|---|---|
| 10 | `pp-enrollment-invitation` | Invitation | **doorgaan zonder uitnodiging: UIT** |
| 20 | `pp-enrollment-prompt` | Prompt | velden `username`, `name`, `email`, `password`, `password_repeat`; validatie `pp-password-policy` |
| 30 | `pp-enrollment-user-write` | User write | altijd nieuwe gebruiker, actief, intern, groep **`pp-pending-players`** |
| 40 | `pp-enrollment-login` | User login | standaard |

Uitnodigingen: Directory → Uitnodigingen, flow `pp-enrollment`, **eenmalig gebruik**, vervaldatum ≤ 1 dag. Uitnodigingslinks (`itoken`) zijn geheim.

### 4.2 `pp-admin-authorization` (step-up MFA voor de adminapp)

| Stage | Type | Kerninstelling |
|---|---|---|
| `pp-admin-totp-validate` | Authenticator validation | alleen TOTP; `seconds=0` (altijd opnieuw vragen); niet geconfigureerd → configureren afdwingen (`default-authenticator-totp-setup`); fout → retry |

De binding `pp-it-admins` wordt **vóór** deze flow gecontroleerd: een niet-beheerder krijgt geen TOTP-vraag.

---

## 5. Beleid

| Beleid | Type | Waarden |
|---|---|---|
| `pp-password-policy` | Password Policy | minimaal 12 tekens; HaveIBeenPwned aan (toegestaan 0); zxcvbn drempel 2; melding "Wachtwoord te zwak: minstens 12 tekens en niet eenvoudig te raden." |

---

## 6. Accounts

| Account | Doel |
|---|---|
| `akadmin` | bootstrap-superuser, gedeeld door beide teamleden (aanvaard risico R-04, ADR-011) |
| `test-pending`, `test-playtester`, `test-media`, `test-map`, `test-it` | testidentiteiten, één per groep; na de opdracht te verwijderen |

Wachtwoorden en TOTP-geheimen staan nergens in de repo.

---

## 7. Controles

```bash
# op media01
sudo ss -tlnp | grep -E '5432|6379'          # geen uitvoer: database en redis niet gepubliceerd
sudo docker compose ps                        # server, worker, postgresql, redis: healthy

# vanaf edge01
curl -s -o /dev/null -w '%{http_code}\n' http://10.20.27.192:9000/-/health/ready/   # 200 = klaar, 503 = DB/Redis-probleem (incident B)

# vanaf een client
curl -sI http://map.pixelpeak.test/           # 302 naar auth.pixelpeak.test (niet ingelogd)
```

Testbewijs: IAM-01 t.e.m. IAM-06, JEL-01/02, MAP-01..03, FAIL-01 in [acceptance-tests.md](../../docs/testing/acceptance-tests.md).
