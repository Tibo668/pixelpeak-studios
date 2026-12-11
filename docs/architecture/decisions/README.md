# Ontwerpbeslissingen (ADR's)

> **ADR** = *Architecture Decision Record*: een kort verslag van één beslissing, met de context, de overwogen opties, de keuze en de gevolgen.
> Formaat per ADR: **Status · Datum · Context · Opties · Beslissing · Gevolgen · Bewijs/test**.

| # | Beslissing | Laag | Status | Datum |
|---|---|---|---|---|
| [ADR-001](ADR-001-vm-basis-en-klonen.md) | drie VM's uit één basis-VM (Full Clone), ballooning uit, geen swap | VM's | aanvaard | 2026-12-01 |
| [ADR-002](ADR-002-ssh-wachtwoord-gedeeld-account.md) | SSH met een wachtwoord en één gedeeld account `student` | beheer | aanvaard (afwijking §6.1) | 2026-12-01/02 |
| [ADR-003](ADR-003-tailscale-policy.md) | Tailscale: tags per VM, geen subnetrouter, Minecraft als enige gebruikersregel, policytests | VPN | aanvaard | 2026-12-03 |
| [ADR-004](ADR-004-traefik-file-provider.md) | Traefik: file provider, geen `docker.sock`, host-netwerk, dashboard op loopback | reverse proxy | aanvaard | 2026-12-03 |
| [ADR-005](ADR-005-access-log-zonder-pad.md) | access log in JSON zonder `RequestPath` en headers | logging | aanvaard (na het incident) | 2026-12-03 |
| [ADR-006](ADR-006-oidc-vs-forward-auth.md) | OIDC voor Jellyfin, forward auth (embedded outpost) voor de kaart en de adminapp | identity | aanvaard | 2026-12-08 |
| [ADR-007](ADR-007-step-up-totp.md) | step-up TOTP alleen voor de adminapp, via een eigen autorisatieflow | identity | aanvaard | 2026-12-08 |
| [ADR-008](ADR-008-enrollment-pending.md) | manuele enrollmentflow, met pending als standaard + een wachtwoordbeleid | identity | aanvaard | 2026-12-08 |
| [ADR-009](ADR-009-minecraft-whitelist-rcon.md) | de whitelist declaratief via `.env` (SYNCHRONIZE), RCON uit | game | aanvaard | 2026-12-03 |
| [ADR-010](ADR-010-kaart-statisch.md) | kaart: eenmalige BlueMap-render + statische nginx | game | aanvaard | 2026-12-07 |
| [ADR-011](ADR-011-gedeeld-akadmin.md) | het gedeelde Authentik-account `akadmin` behouden | identity | aanvaard risico | 2026-12-08 |
| [ADR-012](ADR-012-jellyfin-oidc-details.md) | Jellyfin-OIDC: `extra_hosts`, SAMEORIGIN per route, SSO-start-URL | identity / proxy | aanvaard | 2026-12-08 |
