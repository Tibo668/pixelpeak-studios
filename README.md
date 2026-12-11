# PixelPeak Studios – enterprise-labomgeving

> Integratieopdracht Enterprise Networks (Ch11) · VIVES · duo **Tibo & Mathiss** · deadline 2026-12-11
>
> Een kleine maar samenhangende omgeving voor een game- en mediastudio: **Jellyfin**, **Minecraft**, een **publieke uitnodigingspagina**, een **groepsgebonden wereldkaart** en een **adminapp**, achter **Tailscale**, **Traefik** en **Authentik**, op drie zelfgebouwde Debian-VM's in Proxmox.

**Kernidee:** het **netwerk** beslist *of je een dienst bereikt*; **Authentik** of de **whitelist** beslist *of je hem mag gebruiken*. Elke laag weigert op zich. VPN-toegang, de reverse proxy of een geslaagde login geven nooit automatisch toegang tot alles.

---

## 1. In één oogopslag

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

| Hostname | Wat | Toegang |
|---|---|---|
| `join.pixelpeak.test` | uitnodigingspagina | iedereen in het lab of tailnet, **geen login** |
| `auth.pixelpeak.test` | Authentik (login, enrollment) | iedereen; beheer alleen IT |
| `jellyfin.pixelpeak.test` | mediaserver | `pp-media-users` via OIDC |
| `map.pixelpeak.test` | wereldkaart (op game01) | `pp-map-viewers` via forward auth |
| `admin.pixelpeak.test` | adminapp | `pp-it-admins` + **TOTP** |
| `minecraft.pixelpeak.test` | Minecraft 26.3 (vanilla) | lab rechtstreeks; extern alleen `group:minecraft` via Tailscale; + whitelist |

| VM | LAN | Tailscale | vCPU / RAM / disk |
|---|---|---|---|
| `edge01` | 10.20.27.191 | 100.79.247.2 | 1 / 1,5 GiB / 10 GiB |
| `media01` | 10.20.27.192 | 100.95.194.38 | 2 / 5,5 GiB / 28 GiB |
| `game01` | 10.20.27.193 | 100.84.147.116 | 2 / 3,5 GiB / 12 GiB |

---

## 2. Leeswijzer

**Nieuw in het project?** Lees in deze volgorde:
1. [Architectuuroverzicht](docs/architecture/overview.md): het grote plaatje en de **5 toegangspatronen stap voor stap**;
2. [Zones + toegangsregelmatrix](docs/network/zones-access-matrix.md): 25 verkeersstromen met enforcement point en test-ID;
3. [Acceptatietests](docs/testing/acceptance-tests.md): alle 28 tests met context en bewijs;
4. [Procesdossier](docs/process/procesdossier.md): hoe het tot stand kwam, met de reflectie en het antwoord op de eindvraag.

### 2.1 Per beoordelingscriterium

| Criterium | Waar staat het bewijs? |
|---|---|
| **VM's, containers, resources** | [vm-inventory](proxmox/vm-inventory.md) · [network-plan](proxmox/network-plan.md) · [resource-budget](docs/architecture/resource-budget.md) · [ip-plan](docs/network/ip-plan.md) · ADR-001 · PVE-01 |
| **Toegangsmatrix / securityarchitectuur** | [zones-access-matrix](docs/network/zones-access-matrix.md) · SEC-01/02, PRX-02/03, MAP-03 |
| **Tailscale + Minecraft** | [tailscale-policy](docs/access/tailscale-policy.md) (policy, Split DNS, **padanalyse**, **zichtbaarheidstabel**) · ADR-003/009 · VPN-01..04, DNS-01, MC-01/02 |
| **Traefik / webroutes** | [reverse-proxy](docs/access/reverse-proxy.md) · ADR-004/005 · PRX-01..03, WEB-01/02 |
| **Identity (Authentik)** | [identity-access-matrix](docs/access/identity-access-matrix.md) · [enrollment-lifecycle](docs/access/enrollment-lifecycle.md) · ADR-006/007/008/011/012 · IAM-01..06, JEL-01/02, MAP-01..03, FAIL-01 |
| **Tests + incident** | [acceptance-tests](docs/testing/acceptance-tests.md) · [incident-report](docs/operations/incident-report.md) · [risk-register](docs/testing/risk-register.md) |
| **Repo + proces** | [procesdossier](docs/process/procesdossier.md) · [bijdrageoverzicht](docs/process/bijdrageoverzicht.md) · [installation-runbook](docs/operations/installation-runbook.md) · [decisions/](docs/architecture/decisions/) · [werklog](docs/process/werklog.md) |

---

## 3. Repostructuur

```text
README.md                          ← je bent hier
docs/
  architecture/
    overview.md                    architectuur + 5 toegangspatronen
    resource-budget.md             budget, limieten, metingen (PVE-01)
    decisions/                     ADR-001 … ADR-012
  network/
    ip-plan.md                     adressen, poortcontract, DNS-namen
    zones-access-matrix.md         zones, trust boundaries, 25 stromen
  access/
    tailscale-policy.md            policy, Split DNS, padanalyse, zichtbaarheid
    reverse-proxy.md               Traefik: routes, forward auth, headers, logging
    identity-access-matrix.md      groepen × diensten, OIDC vs. forward auth
    enrollment-lifecycle.md        uitgenodigd → pending → goedgekeurd → gedeactiveerd
  operations/
    installation-runbook.md        reproduceerbare opbouw, laag per laag
    incident-report.md             incident A (token in log) + B (IdP-storing)
  testing/
    acceptance-tests.md            de 28 verplichte tests
    risk-register.md               de resterende risico's + verbetervoorstellen
  process/
    procesdossier.md               §9.1: chronologie, keuzes, bronnen, reflectie
    bijdrageoverzicht.md           bijdrage + reflectie per teamlid
    werklog.md                     de ruwe, chronologische werklog (bron van alles)
proxmox/
  vm-inventory.md · network-plan.md
edge01/   compose.yml · traefik/ · dns/ · firewall/
media01/  compose.yml · authentik/ · adminapp/ · join-page/
game01/   compose.yml · minecraft/ · world-map/ · firewall/
scripts/  game01/pp-docker-user.{sh,service} · media01/docker-user-firewall.{sh,service}
.env.example · .gitignore
```

---

## 4. Snel starten (samenvatting van het runbook)

```bash
# op elke VM, na de basisinstallatie (zie het runbook voor alle stappen en controles)
cd ~/pixelpeak/<vm>            # edge01 | game01   (media01: /srv/pixelpeak/<dienst>)
# .env aanmaken met de variabelen uit .env.example, echte waarden invullen
chmod 600 .env                                  # NOOIT committen
sudo docker compose config --quiet && sudo docker compose up -d
sudo docker compose ps
```

Volledig: [installation-runbook.md](docs/operations/installation-runbook.md).

---

## 5. Security en privacy (§10)

- **Geen secrets in deze repo:** geen wachtwoorden, Tailscale-auth keys of loginlinks, Authentik-uitnodigingslinks, OIDC client secrets, tokens, TOTP-seeds of QR-codes, en geen `code=`/`state=`-waarden.
- **Placeholders:** `<beheerder>@github`, `<playtester>@gmail.com`, `<teammate>@gmail.com`, `<speler>`, `<publiek-IP-school>`.
- **Niet in Git:** `.env` (alleen `.env.example`), de Minecraft-whitelist, de wereld- en volumedata, `map/data` (de Mojang-client) en `map/web` (gegenereerd), mediabestanden.

---

## 6. Status (2026-12-10)

- **28/28** acceptatietests PASS. Geen FAIL of BLOCKED.
- Openstaande verbeteringen: zie het [risicoregister](docs/testing/risk-register.md) (status *open*).
