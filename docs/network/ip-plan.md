# IP-plan (§5.2)

> **Labnetwerk:** `10.20.0.0/16`, gateway en DNS (voor de VM's zelf) `10.20.0.1`.
> **Groepsblok:** `10.20.27.190 – 10.20.27.199`. Dat is een **administratieve reservering, geen subnet**: op de VM's staat het labmasker **/16**, niet /28, /29 of /24.

---

## 1. Adressen in het groepsblok

| Adres | Gebruik | Masker | Opmerking |
|---|---|---|---|
| 10.20.27.190 | **reserve** | – | – |
| 10.20.27.191 | `edge01` | /16 | Traefik (`web-lab`), CoreDNS (lab-view) |
| 10.20.27.192 | `media01` | /16 | backends 8081, 8082, 8096, 9000 (alleen bereikbaar vanaf .191) |
| 10.20.27.193 | `game01` | /16 | Minecraft 25565 (rechtstreeks), kaart 8083 (alleen vanaf .191) |
| 10.20.27.194 | tijdelijk: de basis-VM `debian-base` (9000) | /16 | **vrijgegeven**: de basis-VM is verwijderd op 2026-12-02 |
| 10.20.27.195 – .199 | vrij | – | – |

**Afwijking (gemeld):** de buitenste Proxmox-VM staat op **10.20.27.10/24**, ingesteld door de docent. Dat valt **buiten** ons blok. §4.1 verbiedt de managementinterface of de uplink te wijzigen, dus we laten dat zo. Gevolg: .190 blijft reserve.

**Conflictcontrole:**
- vóór het toewijzen de adressen gepingd;
- de klonen **niet tegelijk** gestart, want ze hadden allemaal .194;
- elke VM gepersonaliseerd (IP, hostname, machine-id, SSH-host-keys) vóór de volgende start.

---

## 2. Tailscale-adressen (100.64.0.0/10, CGNAT)

| Node | Tailscale-IP | MagicDNS |
|---|---|---|
| edge01 | 100.79.247.2 | `edge01.<tailnet>.ts.net` |
| media01 | 100.95.194.38 | `media01.<tailnet>.ts.net` |
| game01 | 100.84.147.116 | `game01.<tailnet>.ts.net` |
| beheerderslaptop (profiel `aa03`) | 100.94.52.111 | – |
| playtesterlaptop (profiel `4dcc`) | 100.123.214.111 | – |

**Let op (overlap):** het school-VPN NetBird gebruikt 100.78.0.0/16, binnen dezelfde CGNAT-ruimte. Geen van onze Tailscale-adressen valt daarin. Draaien beide tegelijk en zijn er verbindingsproblemen, controleer dan eerst `route print`.

---

## 3. Andere relevante adressen en netwerken

| Netwerk / adres | Wat | Waarom relevant |
|---|---|---|
| 10.20.0.1 | lab-gateway + DNS voor de VM's | NAT naar het publieke IP van de school (`<publiek-IP-school>`) |
| 10.21.0.0/16 (gezien als **10.21.2.100**) | het school-VPN (NetBird) na NAT | alle VPN-gebruikers komen met dit bronadres binnen. In `pp_host` toegelaten voor SSH/DNS/HTTP; nftables voegt het samen met 10.20.0.0/16 tot **10.20.0.0/15** |
| 100.78.0.0/16 | NetBird-adresruimte op de laptop | mogelijke overlap met de CGNAT van Tailscale |
| 172.18.0.0/16 e.a. | Docker-bridgenetwerken | intern per VM. Een DNAT naar `172.18.0.3:8080` verschijnt in de LOG van `DOCKER-USER` |

---

## 4. Poortcontract (edge01 ↔ backends)

Afspraak tussen beide teamleden. Alleen samen wijzigen.

| Dienst | Backend (labadres:poort) | Container-poort | Bereikbaar vanaf |
|---|---|---|---|
| Authentik (+ outpost `/outpost.goauthentik.io/`) | 10.20.27.192:9000 | 9000 | alleen 10.20.27.191 |
| Jellyfin | 10.20.27.192:8096 | 8096 | alleen 10.20.27.191 |
| uitnodigingspagina | 10.20.27.192:8081 | 80 | alleen 10.20.27.191 |
| adminapp | 10.20.27.192:8082 | – | alleen 10.20.27.191 |
| wereldkaart | 10.20.27.193:8083 | 8080 | alleen 10.20.27.191 |
| Minecraft | 0.0.0.0:25565 (game01) | 25565 | lab + `group:minecraft` via Tailscale |
| PostgreSQL / Redis | **niet gepubliceerd** | 5432 / 6379 | alleen het Docker-netwerk van Authentik |

---

## 5. DNS-namen (zone `pixelpeak.test`)

| Naam | Lab-view | Tailnet-view |
|---|---|---|
| `jellyfin.pixelpeak.test` | 10.20.27.191 | 100.79.247.2 |
| `auth.pixelpeak.test` | 10.20.27.191 | 100.79.247.2 |
| `admin.pixelpeak.test` | 10.20.27.191 | 100.79.247.2 |
| `join.pixelpeak.test` | 10.20.27.191 | 100.79.247.2 |
| `map.pixelpeak.test` | 10.20.27.191 | 100.79.247.2 |
| `minecraft.pixelpeak.test` | 10.20.27.193 | 100.84.147.116 |
| `ns.pixelpeak.test` (SOA/NS) | 10.20.27.191 | 100.79.247.2 |

**Labclients zonder Tailscale:**
- een NRPT-regel: `Add-DnsClientNrptRule -Namespace ".pixelpeak.test" -NameServers 10.20.27.191`;
- of een (tijdelijk) `hosts`-bestand.
