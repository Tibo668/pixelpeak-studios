# Proxmox-netwerkplan

> **Opdracht (§5.2):** één VirtIO-NIC per VM, rechtstreeks op de bestaande bridge `vmbr0`. **Geen** extra bridge of VLAN. Het labmasker is /16.

## 1. Fysiek/virtueel netwerk

```mermaid
flowchart TB
    INET(("internet")) --- GW["lab-gateway 10.20.0.1<br/>(NAT → publiek IP school)"]
    VPN["school-VPN (NetBird)<br/>gebruikers → NAT 10.21.2.100"] --- GW
    GW --- LAB["labnetwerk 10.20.0.0/16"]
    LAB --- PVE["Proxmox-node 'EnterpriseNetworking'<br/>vmbr0 op ens18 · 10.20.27.10/24 (docent)"]
    PVE --- E["VM 101 edge01<br/>ens18 10.20.27.191/16"]
    PVE --- M["VM 102 media01<br/>ens18 10.20.27.192/16"]
    PVE --- G["VM 103 game01<br/>ens18 10.20.27.193/16"]
    E -. "tailscale0 100.79.247.2" .- TSN(("Tailscale<br/>overlay"))
    M -. "tailscale0 100.95.194.38" .- TSN
    G -. "tailscale0 100.84.147.116" .- TSN
```

| Element | Instelling |
|---|---|
| bridge | `vmbr0` (Linux bridge op `ens18` van de Proxmox-VM), **niet gewijzigd** |
| NIC per VM | 1 × VirtIO, `bridge=vmbr0`, `firewall=1` (doet niets zolang de datacenter-firewall uit staat) |
| IP-configuratie | statisch in `/etc/network/interfaces`: adres /16, gateway 10.20.0.1, DNS 10.20.0.1 |
| Proxmox-firewall | **niet gebruikt**. De filtering gebeurt op de VM's (nftables + `DOCKER-USER`) en in Tailscale |

## 2. Waarom geen extra bridge of VLAN?

- §5.2 verbiedt het expliciet. Alle VM's delen dus **één L2-netwerk**.
- **Gevolg:** segmentatie moet **op de host** gebeuren. Elke VM is zijn eigen grens:
  - `pp_host` (policy drop);
  - `DOCKER-USER` voor gepubliceerde containerpoorten;
  - backendpoorten alleen op het labadres, nooit op `0.0.0.0` (behalve Minecraft, bewust).
- edge01 is de **trust boundary voor webtoegang**, maar **geen** default gateway of NAT-router voor media01/game01 (§5.2). Hun internetverkeer gaat rechtstreeks via 10.20.0.1.

## 3. Verkeerspaden

| Pad | Van → naar | Over | Filter |
|---|---|---|---|
| labgebruiker → web | client → 10.20.27.191:80 | labnetwerk | `pp_host` edge01 |
| tailnetgebruiker → web | client → 100.79.247.2:80 | Tailscale (WireGuard) | Tailscale-policy + `pp_host` (`tailscale0`) |
| Traefik → backend | 10.20.27.191 → 10.20.27.192/.193 | **labnetwerk** (niet Tailscale: geen grant tussen tags) | `DOCKER-USER` op de doel-VM |
| Jellyfin → Authentik (OIDC-backchannel) | container → 10.20.27.191:80 → Traefik → 10.20.27.192:9000 | labnetwerk | `extra_hosts` + `DOCKER-USER` |
| speler → Minecraft (lab) | client → 10.20.27.193:25565 | labnetwerk | whitelist |
| speler → Minecraft (extern) | client → 100.84.147.116:25565 | Tailscale | Tailscale-policy + whitelist |
| IT → SSH | client → VM:22 | labnetwerk of Tailscale | `pp_host` + Tailscale-policy + sshd |
| VM → internet (updates, images, HIBP, Mojang) | VM → 10.20.0.1 → internet | NAT van de school | – (uitgaand toegelaten) |

## 4. Host-firewall `inet pp_host` (samenvatting, input-chain)

| Regel | edge01 | media01 | game01 |
|---|:-:|:-:|:-:|
| `policy drop`, stateful, loopback, ICMP | ✅ | ✅ | ✅ |
| UDP 41641 (Tailscale direct) | ✅ | ✅ | ✅ |
| TCP 22 vanaf 10.20.0.0/15 + `tailscale0` | ✅ | ✅ | ✅ |
| TCP 80 vanaf 10.20.0.0/15 + `tailscale0` | ✅ | – | – |
| TCP/UDP 53 vanaf 10.20.0.0/15 + `tailscale0` | ✅ | – | – |
| broadcast/multicast stil droppen | ✅ | ✅ | ✅ |
| LOG `pp-drop` (5/min) voor de rest | ✅ | ✅ | ✅ |

De poorten die Docker publiceert (media01-backends, game01 25565/8083), passeren **FORWARD** en worden met `DOCKER-USER` beperkt. Zie [zones-access-matrix.md](../docs/network/zones-access-matrix.md) §5.

**Drop-in** `/etc/systemd/system/nftables.service.d/override.conf`:

```ini
[Service]
ExecStop=
ExecStop=/usr/sbin/nft delete table inet pp_host
```

Zonder deze drop-in wist `systemctl restart nftables` ook de regels van Docker en Tailscale (`flush ruleset`).
