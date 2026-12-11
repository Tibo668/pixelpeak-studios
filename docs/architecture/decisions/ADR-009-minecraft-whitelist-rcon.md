# ADR-009 – Minecraft: de whitelist declaratief, RCON uit

**Status:** aanvaard · **Datum:** 2026-12-03 · **Door:** Tibo

## Context
§6.11 vraagt:
- vanilla, een vaste versie, online-mode;
- de whitelist aan, RCON uit;
- ≤ 5 spelers, heap ≤ 2 GB, container ≤ 2,5 GB;
- een persistente wereld.

Zonder RCON is er geen console-kanaal om de whitelist te beheren.

## Beslissing
- Image `itzg/minecraft-server:2026.11.1-java25`, `TYPE=VANILLA`, `VERSION=26.3`, `EULA=TRUE`.
- `ENABLE_RCON=FALSE`: het image zet RCON standaard **aan**, dus deze regel is noodzakelijk. Alleen poort 25565 is gepubliceerd.
- De whitelist **declaratief**:
  - `WHITELIST=${MC_WHITELIST}` uit `.env` (chmod 600, **niet in Git**);
  - `EXISTING_WHITELIST_FILE=SYNCHRONIZE`: `.env` is de enige waarheid;
  - `ENFORCE_WHITELIST`: een verwijderde speler wordt meteen gekickt.
- `MAX_PLAYERS=5`, `MEMORY=2G`, `mem_limit 2560m`, `cpus 1.5`, view 6 / simulation 4.
- Het volume `mc-data`, `stop_grace_period: 60s`.

## Gevolgen
- ➕ Offboarding = één regel uit `.env` halen + `up -d` (reproduceerbaar, IAM-06).
- ➖ Een whitelistwijziging herstart de container (korte onderbreking).
- ➖ Het labpad heeft alleen de whitelist als controle (bewust, §6.11).

## Bewijs
MC-01, MC-02, IAM-06 deel B, de persistentietest (`down` + `up`).
