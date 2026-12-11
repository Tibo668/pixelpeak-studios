# Tailscale: nodes, policy, Split DNS, padanalyse en zichtbaarheid (§6.4)

> **Rol van Tailscale in dit project:** in de eerste plaats **externe bereikbaarheid**. Een tailnetlid mag DNS en Traefik op edge01 bereiken. Daarmee heeft hij nog **geen applicatierechten**: die geeft Authentik.
> **Uitzondering:** Minecraft. Dat is de enige functionele gebruikersautorisatie in de policy: alleen `group:minecraft` mag naar TCP/25565 op `tag:game`.
> **Privacy (§10):** e-mailadressen staan als `<beheerder>@github`, `<playtester>@gmail.com` en `<teammate>@gmail.com`; het publieke IP als `<publiek-IP-school>`. Er zijn geen loginlinks, auth keys of uitnodigingslinks opgenomen.

---

## 1. Nodes en identiteiten

| Node | Tailscale-IP | Tag | Eigenaar | Opties bij `tailscale up` |
|---|---|---|---|---|
| `edge01` | 100.79.247.2 | `tag:edge` | `tagged-devices` | `--hostname=edge01 --advertise-tags=tag:edge --accept-dns=false` |
| `media01` | 100.95.194.38 | `tag:media` | `tagged-devices` | idem, met `tag:media` |
| `game01` | 100.84.147.116 | `tag:game` | `tagged-devices` | idem, met `tag:game` |

- **Tags horen bij nodes, groepen bij mensen.** Een getagde node is eigendom van zijn tag en niet van een persoon. Zijn sleutel vervalt niet, en hij blijft werken als een teamlid vertrekt.
- **Geen subnetrouter, geen exit node, geen Tailscale SSH.** Er worden geen routes naar het groepsblok of het labnetwerk geadverteerd.
- **`--accept-dns=false`** op de servers: edge01 is zelf de DNS-server, dus resolven via zichzelf mag niet.
- **Installatie:** via de officiële repository `pkgs.tailscale.com/stable/debian trixie` (versie 1.106.3), met een GPG-sleutel. Zie het [runbook](../operations/installation-runbook.md).

| Persoon / rol | Tailscale-login | Consolerol | Groep |
|---|---|---|---|
| beheerder (Tibo) | `<beheerder>@github` | Owner | `group:it-admins` |
| reservebeheerder (teammate) | `<teammate>@gmail.com` | Admin | `group:it-admins` |
| playtester (testidentiteit) | `<playtester>@gmail.com` | Member | `group:minecraft` |

§6.4 vraagt één beheerder en minstens één reservebeheerder. Testidentiteiten blijven Member.

---

## 2. De policy (geredigeerd)

```json
{
  "groups": {
    "group:it-admins": ["<beheerder>@github", "<teammate>@gmail.com"],
    "group:minecraft": ["<playtester>@gmail.com"]
  },
  "tagOwners": {
    "tag:edge":  ["group:it-admins"],
    "tag:media": ["group:it-admins"],
    "tag:game":  ["group:it-admins"]
  },
  "grants": [
    {"src": ["autogroup:member"], "dst": ["tag:edge"], "ip": ["tcp:80", "tcp:53", "udp:53"]},
    {"src": ["group:minecraft"],  "dst": ["tag:game"], "ip": ["tcp:25565"]},
    {"src": ["group:it-admins"],  "dst": ["tag:edge", "tag:media", "tag:game"], "ip": ["tcp:22"]}
  ],
  "tests": [
    {
      "src":    "<beheerder>@github",
      "accept": ["tag:edge:80", "tag:edge:53", "tag:edge:22", "tag:media:22", "tag:game:22"],
      "deny":   ["tag:media:8096", "tag:media:9000", "tag:game:25565", "tag:game:25575", "tag:game:8083"]
    },
    {
      "src":    "<playtester>@gmail.com",
      "accept": ["tag:game:25565", "tag:edge:80", "tag:edge:53"],
      "deny":   ["tag:game:22", "tag:edge:22", "tag:media:22", "tag:media:8096", "tag:game:25575"]
    },
    {
      "src":    "<teammate>@gmail.com",
      "accept": ["tag:edge:80", "tag:edge:53", "tag:edge:22", "tag:media:22", "tag:game:22"],
      "deny":   ["tag:game:25565", "tag:game:25575", "tag:game:8083", "tag:media:8096"]
    }
  ]
}
```

### 2.1 Waarom zo?

| Regel | Waarom |
|---|---|
| **De standaardpolicy (`* → *`) volledig vervangen** | de standaard laat iedereen overal toe, in strijd met §6.3 ("tailnet ≠ alle nodes/poorten") |
| `autogroup:member` → `tag:edge` 80, 53 | elke tailnetgebruiker bereikt Traefik en DNS. Authentik beslist over de applicatie (de §6.4-tabel) |
| `group:minecraft` → `tag:game` 25565 | de **enige** functionele gebruikersregel. De groep is beperkt en wordt pas na goedkeuring gevuld |
| `group:it-admins` → alle tags tcp:22 | beheer via gewone OpenSSH. Admins krijgen **geen** 25565, 8083 of 8096 (least privilege) |
| `tagOwners` = `group:it-admins` | niemand anders kan een toestel als server vermommen |
| geen `ssh`-sectie | SSH blijft afgehandeld door Linux-accounts en sshd, niet door Tailscale of Authentik |
| geen grant tussen tags | servers kunnen elkaar via het tailnet niet bereiken. Een gecompromitteerde node kan niet lateraal bewegen. Traefik → backends loopt over het labnetwerk (met `DOCKER-USER`) |
| **`tests`** | Tailscale voert de tests uit bij **elke** save en weigert een policy waarvan een test faalt. Zo krijg je automatische regressietests (bewezen toen een placeholder-e-mail een test liet falen) |

### 2.2 Wat de policy betekent per identiteit

| Identiteit | edge01:80/53 | edge01:22 | media01:22 | game01:22 | game01:25565 | media01:8096/9000 | game01:8083 | 25575 |
|---|---|---|---|---|---|---|---|---|
| gewone member (Staff) | ✅ | ⛔ | ⛔ | ⛔ | ⛔ | ⛔ | ⛔ | ⛔ |
| `group:minecraft` | ✅ | ⛔ | ⛔ | ⛔ | ✅ | ⛔ | ⛔ | ⛔ |
| `group:it-admins` | ✅ | ✅ | ✅ | ✅ | ⛔ | ⛔ | ⛔ | ⛔ |

Dit komt overeen met de tabel uit §6.4: gewone tailnetgebruiker = Traefik/DNS wel, 25565 niet; Minecraft-groep = beide.

### 2.3 Host-firewall op `tailscale0` (de tweede laag)

De Tailscale-policy beslist **wie**. `pp_host` beslist **welke poorten** de VM op `tailscale0` accepteert:

| VM | Regels voor `tailscale0` in `pp_host` |
|---|---|
| alle VM's | `udp dport 41641 accept` (WireGuard, voor directe paden) · `iifname "tailscale0" tcp dport 22 accept` |
| edge01 | + `iifname "tailscale0" tcp dport 80 accept` · `iifname "tailscale0" meta l4proto {tcp,udp} th dport 53 accept` |
| game01 | 25565 is een gepubliceerde Docker-poort (FORWARD, niet INPUT). De Tailscale-policy filtert die op de node |

---

## 3. Split DNS

**Instelling:** Tailscale-console → DNS → Nameservers → Custom `100.79.247.2`, **Restrict to domain** = `pixelpeak.test`.

```mermaid
flowchart LR
    C["tailnetclient"] -->|"*.pixelpeak.test"| TV["CoreDNS op 100.79.247.2<br/>(tailnet-view)"]
    C -->|"al de rest (google.com …)"| R["gewone resolver<br/>van het toestel"]
    L["labclient<br/>(NRPT of hosts)"] -->|"*.pixelpeak.test"| LV["CoreDNS op 10.20.27.191<br/>(lab-view)"]
```

| Naam | Lab-view (`bind 10.20.27.191`) | Tailnet-view (`bind 100.79.247.2`) |
|---|---|---|
| `jellyfin`, `auth`, `admin`, `join`, `map` | 10.20.27.191 (Traefik) | 100.79.247.2 (Traefik) |
| `minecraft` | 10.20.27.193 | 100.84.147.116 |

**Waarom twee views:**
- tailnetclients kunnen 10.20.27.x niet bereiken (geen subnetrouter), dus zij krijgen Tailscale-adressen;
- labclients krijgen labadressen.

Het adres waarop de vraag binnenkomt, bepaalt de view.

**Geen open resolver:**
- alleen de zone `pixelpeak.test` wordt beantwoord, andere domeinen krijgen REFUSED;
- een onbekende naam geeft NXDOMAIN, een AAAA-vraag geeft NODATA;
- er zijn echte zonebestanden met SOA en NS.

**Test:** DNS-01 PASS. Gebruik `Resolve-DnsName`; `nslookup` negeert Split DNS op Windows.

---

## 4. Padanalyse: direct, peer relay of DERP (§6.4)

**Opstelling (2026-12-07):**
- de laptop **thuis**, achter de NAT van de provider;
- de VM's in het lab, achter de NAT van de school.

Er zitten dus twee NAT's tussen. We hebben **geen** pad kunstmatig afgedwongen (§14).

### 4.1 `tailscale netcheck`

| Veld | Laptop (thuis) | edge01 (school) | Betekenis |
|---|---|---|---|
| UDP | true | true | UDP naar buiten mag, dus een direct pad is mogelijk |
| IPv4 / IPv6 | yes / yes | yes / **no** | het lab heeft geen publieke IPv6, dus alleen IPv4 |
| MappingVariesByDestIP | false | false | **"makkelijke" NAT** (endpoint-independent) aan beide kanten, dus hole punching lukt |
| PortMapping | – | – | geen UPnP/NAT-PMP/PCP; dat is niet nodig |
| Nearest DERP | Amsterdam 25,6 ms | Amsterdam 16,5 ms | de terugvalrelay |

### 4.2 `tailscale ping` (laptop → VM)

| Doel | Eerste pongs | Daarna | Latency |
|---|---|---|---|
| edge01 | 2× timeout, dan `via DERP(lhr)` | `via <publiek-IP-school>:1358` | 43 → **18 ms** |
| game01 | `via DERP(ams)` | `via <publiek-IP-school>:1359` | ±37 → **20 ms** |
| media01 | `via DERP(ams)` | `via <publiek-IP-school>:1357` | ±43 → **31 ms** |

`tailscale status` daarna: `active; direct <publiek-IP-school>:135x` voor alle drie.

### 4.3 Interpretatie

```mermaid
sequenceDiagram
    participant L as laptop (thuis-NAT)
    participant DE as DERP-relay (ams/lhr)
    participant V as VM (school-NAT)
    L->>DE: 1. eerste pakketten via de relay (meteen verbinding)
    DE->>V: doorgestuurd (versleuteld, de relay kan niet meelezen)
    L-->>V: 2. tegelijk: UDP hole punching naar elkaars publieke endpoint
    V-->>L: 2. idem
    L->>V: 3. direct pad (UDP 41641 ↔ NAT-poort 135x), latency ±halveert
```

- Tailscale start **altijd via DERP**, zodat er meteen verbinding is. Daarna schakelt het over naar een **direct pad** zodra NAT traversal lukt.
- De drie VM's delen **één publiek IP** van de school, maar krijgen elk een **eigen externe poort** (1357/1358/1359).
- Een direct pad lukt dankzij twee dingen: `udp dport 41641 accept` in `pp_host`, en de makkelijke NAT aan beide kanten.
- **Wanneer zou het via DERP of een peer relay blijven?** Als één kant een harde/symmetrische NAT heeft (`MappingVariesByDestIP: true`) of UDP blokkeert. Het blijft dan werken, maar met een hogere latency.
- **Peer relay** (een eigen relaynode in het tailnet) gebruiken we niet: het directe pad lukt.

---

## 5. Zichtbaarheidstabel (§6.4)

### 5.1 Wie ziet wat op welke laag?

Deze tabel beantwoordt: *welke partij ziet welke informatie als een playtester Minecraft speelt via Tailscale?*

| Waarnemer | Ziet het **bestaan** van de verbinding (IP's, poorten, timing, volume) | Ziet de **inhoud** | Ziet **wie** (identiteit) | Opmerking |
|---|---|---|---|---|
| **lokaal netwerk** (thuis-wifi, schoolnetwerk) | ja: UDP van/naar een publiek IP, de grootte en de timing | **nee**: WireGuard-versleuteld | nee, alleen het toestel/MAC | ziet hooguit "dit toestel gebruikt Tailscale" |
| **ISP** | ja: de publieke IP's van beide kanten of van de DERP, het volume | **nee** | nee (wel de abonnee) | – |
| **Tailscale-coördinatieserver** | ja: welke nodes bestaan, endpoints, wie online is, de policy | **nee**: geen dataverkeer, alleen control plane | **ja**: de loginidentiteit van elke node | vertrouwd voor sleuteldistributie en de policy |
| **DERP-relay** (alleen bij de opstart of terugval) | ja: welke nodes via de relay praten, het volume | **nee**: end-to-end versleuteld | node-sleutels, geen accountnaam in de data | bij een direct pad niet meer in het datapad |
| **bestemmingsdienst** (Minecraft op game01) | ja: het bron-IP = **Tailscale-IP** van de speler (bv. 100.123.214.111) | **ja**: na decryptie op de node | **ja**: het Minecraft-account (UUID) | de serverlog: `<speler>[/100.123.214.111:…] logged in` |

Voor **webdiensten** is de bestemming Traefik. Die ziet het Tailscale-IP, de Host-header en (na de login) de Authentik-identiteit. De access log bewaart het pad bewust **niet** (zie het [incident](../operations/incident-report.md)).

### 5.2 Visibility filtering: welke node ziet welke peer?

Tailscale toont een peer alleen als er in **minstens één richting** een grant tussen beide is. Bron: `tailscale status` per node, 2026-12-07 / 2026-12-10.

| ↓ toestel / ziet → | edge01 | game01 | media01 | beheerderslaptop | playtesterlaptop | laptop teammate |
|---|---|---|---|---|---|---|
| **edge01** | – | ❌ | ❌ | ✅ | ✅ | ✅ |
| **game01** | ❌ | – | ❌ | ✅ | ✅ | ✅¹ |
| **media01** | ❌ | ❌ | – | ✅ | ❌ | ✅¹ |
| **beheerderslaptop** (`it-admins`) | ✅ | ✅ | ✅ | – | ❌ | ❌ |
| **playtesterlaptop** (`minecraft`) | ✅ | ✅ | ❌ | ❌ | – | ❌ |
| **laptop teammate** (`it-admins`) | ✅ | ✅¹ | ✅¹ | ❌ | ❌ | – |

¹ Sinds 2026-12-07 zit de teammate in `group:it-admins`, met een grant tcp:22 naar alle tags. Daarvóór was hij een gewone member en zag hij **alleen edge01**: het bewijs dat een media-only gebruiker game01 niet eens ziet (VPN-03).

**Belangrijk:** zichtbaarheid is een **gevolg** van de grants en geen vervanging ervan.
- Een ping naar een zichtbare node kan lukken terwijl de poort dicht is: de playtester pingt edge01, maar `22` is False.
- De poortfilter blijft de echte controle.

---

## 6. Policywijzigingen en propagatie

- **Offboarding test (IAM-06, 2026-12-10):** de groep leegmaken en de test aanpassen gebeurt in **één** JSON-save. Doe je ze apart, dan faalt de testcontrole in beide volgordes.
- **Propagatie:** de eerste test na de save gaf nog True, enkele seconden later False. Er is dus een kort venster waarin oude rechten gelden (risico R-14).
- **Fout onderweg:** `[""]` (een lege tekst als lid) in plaats van `[]` (een lege lijst). Gezien en verbeterd vóór het opslaan.
- Elke policywijziging staat in de **Configuration audit log** van Tailscale.

---

## 7. Opruimplan na de opdracht (§6.4)

| Wat | Hoe | Wie |
|---|---|---|
| de drie VM-nodes | `sudo tailscale logout` op de VM, daarna **Remove** in de console (Machines) | beheerder |
| het playtestertoestel (`laptop-van-tibo-1`) + het profiel `4dcc` | `tailscale switch 4dcc` → `tailscale logout`; het toestel verwijderen in de console | Tibo |
| het per ongeluk aangemaakte persoonlijke tailnet van het playtesteraccount (profiel `797d`) | `tailscale switch 797d` → `logout`; het tailnet verwijderen via de console van dat account | Tibo |
| de laptop van de beheerder | `tailscale logout` + de client verwijderen | Tibo |
| de laptop van de teammate | idem | teammate |
| de groepen + de policy | `group:minecraft` en `group:it-admins` leegmaken | beheerder |
| het tailnet zelf | na de verdediging en de quotering: verwijderen in de instellingen | beheerder |
| de Windows-NRPT-regel (indien gebruikt) | `Get-DnsClientNrptRule \| Remove-DnsClientNrptRule` | wie hem aanmaakte |
| tijdelijke rechten | geen auth keys aangemaakt (interactieve login), dus niets in te trekken | – |
