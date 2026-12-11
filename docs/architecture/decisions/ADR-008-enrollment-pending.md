# ADR-008 – Enrollment alleen met een uitnodiging, pending als standaard

**Status:** aanvaard · **Datum:** 2026-12-08 · **Door:** Tibo

## Context
- §6.6: zelfregistratie alleen met een geldige, tijdsgebonden uitnodiging.
- Een nieuw account krijgt **geen** rechten.
- Authentik 2025.10 bood geen kant-en-klare blueprint voor invitation enrollment.

## Beslissing
- De flow `pp-enrollment` manueel opgebouwd: invitation (**zonder uitnodiging = stop**) → prompt (5 velden + `pp-password-policy`) → user write (**groep `pp-pending-players`**) → login.
- De uitnodigingen: **eenmalig**, een vervaldatum ≤ 1 dag, persoonlijk bezorgd. Nooit op de publieke pagina, in Git of in screenshots.
- Het wachtwoordbeleid: lengte ≥ 12, HIBP (k-anonymity), zxcvbn ≥ 2. Toegevoegd na de bevinding "wachtwoord = gebruikersnaam aanvaard".
- De flow-authenticatie: *Require no authentication*, zodat een ingelogde gebruiker geen tweede account kan maken.

## Gevolgen
- ➕ Registratie ≠ toelating; elke goedkeuring is een bewuste beheeractie (en staat in de audit).
- ➖ HIBP vraagt uitgaand internet (R-07).
- ➖ De audit van een groepswijziging toont niet welke gebruiker toegevoegd werd. Koppelen via het tijdstip.

## Bewijs
IAM-03/04/05/06, [enrollment-lifecycle.md](../../access/enrollment-lifecycle.md).
