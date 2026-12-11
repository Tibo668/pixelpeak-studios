# ADR-007 – Step-up TOTP alleen voor de adminapp

**Status:** aanvaard · **Datum:** 2026-12-08 · **Door:** Tibo

## Context
§6.9 vraagt TOTP als **step-up** MFA voor de adminapp. Spelers en medewerkers hebben geen extra drempel nodig.

## Opties
| Optie | Beoordeling |
|---|---|
| MFA in de standaard-loginflow voor iedereen | zwaarder voor playtesters, niet gevraagd |
| **een eigen autorisatieflow op de admin-provider** | **gekozen**: alleen de gevoeligste app krijgt een tweede factor |

## Beslissing
- Flow `pp-admin-authorization`: één stage `pp-admin-totp-validate` (Authenticator validation):
  - **alleen TOTP** (geen statische back-upcodes);
  - **`seconds=0`**: altijd opnieuw vragen, een recente MFA van elders telt niet;
  - niet geconfigureerd → **configureren afdwingen** (`default-authenticator-totp-setup`);
  - een fout antwoord → RETRY.
- Provider `pp-admin-provider`: token **`hours=1`**.
- De groepsbinding `pp-it-admins` wordt **vóór** de flow gecontroleerd: een niet-admin krijgt geen TOTP-vraag.

## Gevolgen
- ➕ Een gestolen wachtwoord alleen volstaat niet voor beheer.
- ➖ Het TOTP-geheim van `test-it` staat op een persoonlijke telefoon en moet na de opdracht verwijderd worden (R-18).

## Bewijs
IAM-01 a–e.
