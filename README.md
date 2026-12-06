# win-setup

Configuració ràpida d'un Windows 11 de treball: eines d'admin, rendiment, estètica fosca,
privacitat i carpetes amb accessos directes a l'escriptori. Amb **menú interactiu** que mostra
què està fet (`[X]`), parcial (`[~]`) o pendent (`[ ]`) i deixa triar què aplicar.

PowerShell **com a administrador**:

```powershell
irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex
```

Sense menú (fa tot el que falta i surt):

```powershell
$env:WS_AUTO='1'; irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex
```

Només actualitzacions, sense menú:

```powershell
$env:WS_AUTO='update'; irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex
```

Es pot executar tants cops com calgui: només toca el que falta.
Deixa un informe amb el % completat a `C:\Tools\Informe-Setup.txt`.

## Menú

1. Estat general
2. Programes (winget): tria per número (`1,3,5-8`), `t` = pendents, `a` = tots
3. Components: scripts `.ps1`, Sysinternals, PATH, OpenSSH, RSAT
4. Configuració: energia, serveis, registre (rendiment, aparença, privacitat), fons negre, dreceres
5. Fer-ho tot
6. **Actualitzar-ho tot**: `winget upgrade --all` + Windows Update (PSWindowsUpdate). Sense preguntes, es pot repetir sempre
