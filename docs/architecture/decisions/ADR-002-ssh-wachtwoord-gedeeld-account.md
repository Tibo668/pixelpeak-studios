# ADR-002 – SSH met een wachtwoord en één gedeeld account `student`

**Status:** aanvaard, **bewuste afwijking** van §6.1 ("SSH-sleutels") en §6.4 ("geen gedeelde accounts") · **Datum:** 2026-12-01/02 · **Door:** team

## Context
- §6.1 vraagt SSH-sleutels.
- De docent wil met een wachtwoord kunnen inloggen.
- Het team koos voor eenvoud: één beheeraccount.

## Opties
| Optie | Beoordeling |
|---|---|
| a. alleen sleutels; de docent via de Proxmox-console | het veiligst, minder praktisch voor de docent |
| b. sleutels voor het team + `Match User docent` met een wachtwoord | een goed compromis, meer beheer |
| **c. een wachtwoord voor iedereen, één account `student`** | **gekozen** op vraag van de docent, het eenvoudigst |

## Beslissing
`/etc/ssh/sshd_config.d/10-pixelpeak.conf` op alle VM's:

```
PermitRootLogin no
PasswordAuthentication yes
MaxAuthTries 3
LoginGraceTime 30
AllowUsers student
```

## Compenserende maatregelen
- root vergrendeld + `PermitRootLogin no`;
- `AllowUsers student`: elk ander account wordt geweigerd, nog vóór de wachtwoordcontrole;
- `MaxAuthTries 3`, `LoginGraceTime 30`;
- netwerk: SSH alleen vanaf 10.20.0.0/15 (lab + school-VPN) en `tailscale0`, en in Tailscale alleen voor `group:it-admins`;
- een sterk, uniek wachtwoord, nooit in Git, chat of screenshots;
- de werklog vermeldt wie wat deed (de traceerbaarheid die `auth.log` niet biedt).

## Gevolgen
- ➖ Brute force is in theorie mogelijk vanaf het labnetwerk. ➖ Geen individuele traceerbaarheid in `auth.log`.
- Risico R-05 in het [risicoregister](../../testing/risk-register.md).
- Productie: persoonlijke accounts, alleen sleutels.

## Bewijs
- MGT-01 en VPN-04 (een onbekend account → `Too many authentication failures`).
- Root: `not listed in AllowUsers`.
