# ADR-011 – Het gedeelde Authentik-beheeraccount `akadmin` behouden

**Status:** aanvaard risico · **Datum:** 2026-12-08 · **Door:** team (beide leden)

## Context
- De audit van de goedkeuring toonde `akadmin` als uitvoerder.
- Beide teamleden gebruiken dat bootstrap-account.
- §6.4 vraagt geen gedeelde accounts.

## Opties
| Optie | Beoordeling |
|---|---|
| persoonlijke admin-accounts, `akadmin` alleen als break-glass | het beste voor de traceerbaarheid |
| **`akadmin` gedeeld houden** | **gekozen** door het team (eenvoud, tijd) |

## Compenserende maatregelen
- een sterk, uniek wachtwoord, niet in Git of de chat;
- het client-IP in elk audit-event onderscheidt de beheerders (Tibo via Tailscale 100.94.52.111, de teammate via het school-VPN 10.21.2.100);
- de werklog vermeldt bij elke beheeractie wie ze uitvoerde.

## Gevolgen
De audit bewijst *welk account*, niet *welke persoon*. Dit staat als R-04 in het [risicoregister](../../testing/risk-register.md). Het is niet opnieuw ter discussie gesteld: een teambeslissing.
