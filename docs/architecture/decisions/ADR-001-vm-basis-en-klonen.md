# ADR-001 – Drie VM's uit één basis-VM

**Status:** aanvaard · **Datum:** 2026-12-01 · **Door:** Tibo

## Context
§5.1 vraagt drie Debian-VM's binnen 5 vCPU, ± 10,5 GB RAM en 50 GB disk. §4.1 verbiedt geheugenovercommit en onnodige VM's of snapshots, en vereist ≥ 15 GB vrije opslag.

## Opties
| Optie | Beoordeling |
|---|---|
| A. drie keer apart installeren | traag, de kans op verschillen tussen de VM's is groter |
| **B. één basis-VM (`debian-base`, netinst, alleen SSH + de standaardtools), daarna 3 × Full Clone** | **gekozen**: identiek, reproduceerbaar, sneller |
| C. een Proxmox-template + linked clones | linked clones hangen af van de template, die we daarna niet meer mogen verwijderen |

## Beslissing
- Basis-VM 9000: Debian 13 netinst zonder desktop, root vergrendeld (de eerste gebruiker krijgt sudo), updates + `qemu-guest-agent`.
- Drie Full Clones (101/102/103). Elke kloon gepersonaliseerd: IP, hostname, `/etc/hosts`, een nieuwe machine-id, nieuwe SSH-host-keys.
- **Ballooning uit**, zodat er geen overcommit is.
- Op media01 en game01 de **swap-partitie verwijderd**, zodat `sda1` kon groeien (`growpart` + `resize2fs`).
- De basis-VM daarna **verwijderd**.

## Gevolgen
- ➕ Identieke baseline en een snelle opbouw.
- ➖ Fout gevonden: de klonen erfden 1 vCPU. Opgelost met Cores = 2 + een koude start. **Les:** in de VM zelf controleren (`nproc`, `free -h`, `lsblk`).
- ➖ Geen swap: een container zonder limiet kan de VM onder druk zetten. Daarom krijgt elke container een `mem_limit`.

## Bewijs
PVE-01, [vm-inventory.md](../../../proxmox/vm-inventory.md).
