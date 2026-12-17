# win-setup (PÚBLIC)

Configuració ràpida d'un Windows 11 de treball amb **menú interactiu**: eines d'admin, rendiment, estètica fosca, privacitat, carpetes i dreceres. S'executa amb `irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex` (PowerShell com a administrador). **Repo públic**: res de dades personals, claus ni noms de clients.

## Estat (17-12-2026)
Funcional i estable; sense pendents anotats. Un sol fitxer, `Setup-Win.ps1` (≈650 línies); `README.md` descriu el menú.

## Com funciona
- Menú: 1 Estat · 2 Programes (winget; `1,3,5-8`, `t` = pendents, `a` = tots) · 3 Components (scripts, Sysinternals, PATH, OpenSSH, RSAT) · 4 Configuració (energia, serveis, registre, fons negre, dreceres) · 5 Fer-ho tot · 6 Actualitzar-ho tot · 7 Desfer (rollback).
- **Idempotent**: només toca el que falta; marca `[X]` fet, `[~]` parcial, `[ ]` pendent. Informe amb % a `C:\Tools\Informe-Setup.txt`.
- **Rollback**: la 1a vegada que s'aplica un ítem, desa l'estat anterior a `C:\Tools\win-setup-estat.xml`; Desfer ho restaura (en ordre invers, amb confirmació `SI`). No es pot desfer: Windows Update, versions noves de programes i apps de Windows eliminades.
- Variables: `WS_AUTO=1` (tot, sense menú), `WS_AUTO=update` (només actualitzacions).
- Què es pot fer amb `irm | iex`: el codi s'executa tal com és a `main`; tot canvi ha de ser compatible amb PowerShell 5.1 i no pot dependre de fitxers locals.

## Normes de treball (Àlex)
- Català, concís, sense farciment. Si fa una pregunta o un dubte, només respon: no toquis res fins que ho digui.
- Un canvi = una PR. S'ajunta amb *squash* quan el CI és verd (si n'hi ha). No facis deploys: els fa ell.
- Passos de terminal amb `vim` (no `nano`). Codi comentat per blocs.
- Mai contrasenyes, claus ni tokens en codi, notes ni README.
- En acabar una sessió: posa al dia l'**Estat** d'aquest fitxer i afegeix una entrada a `docs/historial.md`.
