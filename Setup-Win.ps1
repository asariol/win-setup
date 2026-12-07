# =====================================================================
#  win-setup  -  Configuració ràpida d'un Windows 11 de treball
#  Ús (PowerShell com a administrador):
#     irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex
#  Sense menú (ho fa tot, només el que falta):
#     $env:WS_AUTO='1'; irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex
#  Només actualitzacions (winget + Windows Update), sense menú:
#     $env:WS_AUTO='update'; irm https://raw.githubusercontent.com/asariol/win-setup/main/Setup-Win.ps1 | iex
#
#  ARQUITECTURA (nivell scripting)
#   1. DADES    : llistes de programes, claus de registre i dreceres.
#   2. ITEMS    : tot es converteix en una llista d'ítems amb la mateixa forma
#                 (Secció, Grup, Nom, Tipus, Dades, Test, Run).
#   3. MOTOR    : Test-It (diu si l'ítem està fet: ok / part / no)
#                 Run-It  (l'aplica i en mostra el resultat).
#   4. MENÚ     : llista els ítems amb [X] fet, [~] parcial, [ ] pendent,
#                 i deixa triar quins aplicar. Es pot repetir tants cops com es vulgui.
# =====================================================================

$ProgressPreference = 'SilentlyContinue'
$global:HKE = 'HKCU\Software\Microsoft\Windows\CurrentVersion\'   # 'E\' dins de les claus = aquest prefix
$global:Res = @{}                                                  # resultat de l'última execució per ítem
$global:NeedExplorer = $false                                      # cal reiniciar l'Explorador al final?

# ---------------------------------------------------------------------
# 0. COMPROVACIONS PRÈVIES
# ---------------------------------------------------------------------
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Executa PowerShell com a administrador.' -ForegroundColor Red; return
}
if (-not (Get-Command winget -EA 0)) {
    Write-Host "No trobo winget. Actualitza 'App Installer' des de Microsoft Store." -ForegroundColor Red; return
}
New-Item -ItemType Directory -Path C:\Tools\Scripts -Force | Out-Null
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}          # accents correctes a la sortida de winget
Set-ExecutionPolicy Bypass -Scope Process -Force -EA 0                              # només aquesta sessió: permet carregar mòduls (PSWindowsUpdate)

# ---------------------------------------------------------------------
# 1. DADES
# ---------------------------------------------------------------------

# --- 1a. Programes (winget):  Grup | ID de winget | Nom | Comentari ---
$global:AppsData = @(
 'Editors|Notepad++.Notepad++|Notepad++|Editor de text per a logs i configs',
 'Editors|vim.vim|Vim|Editor de text avançat',
 'Consola|Microsoft.PowerShell|PowerShell 7|Shell moderna i scripts',
 'Consola|Microsoft.WindowsTerminal|Windows Terminal|Terminal amb pestanyes',
 'Consola|Git.Git|Git i Git Bash|Control de versions i comandes tipus Linux',
 'Navegadors|Mozilla.Firefox|Firefox|Navegador de codi obert',
 'Navegadors|Google.Chrome|Google Chrome|Navegador de Google',
 'Navegadors|Brave.Brave|Brave|Navegador centrat en la privacitat',
 'Xarxa|Famatech.AdvancedIPScanner|Advanced IP Scanner|Escaneig de Xarxa',
 'Xarxa|WiresharkFoundation.Wireshark|Wireshark|Captura i anàlisi de paquets',
 'Xarxa|Insecure.Nmap|Nmap|Escàner de ports i equips (consola)',
 'Xarxa|WireGuard.WireGuard|WireGuard|Client VPN',
 'Accés Remot|PuTTY.PuTTY|PuTTY|Client SSH i serial',
 'Accés Remot|WinSCP.WinSCP|WinSCP|Transferència SFTP i SCP',
 'Accés Remot|TimKosse.FileZilla.Client|FileZilla|Client FTP i SFTP',
 'Accés Remot|mRemoteNG.mRemoteNG|mRemoteNG|Connexions RDP i SSH en pestanyes',
 'Accés Remot|AnyDesk.AnyDesk|AnyDesk|Suport remot als clients',
 'Accés Remot|RustDesk.RustDesk|RustDesk|Suport remot de codi obert',
 'Sistema|voidtools.Everything|Everything|Cerca instantània de fitxers',
 'Sistema|NirSoft.NirLauncher|NirSoft NirLauncher|Utilitats de diagnòstic',
 'Sistema|7zip.7zip|7-Zip|Compressor i descompressor',
 'Dades i Recuperació|mh-nexus.HxD|HxD|Editor hexadecimal',
 'Dades i Recuperació|WinMerge.WinMerge|WinMerge|Comparador de fitxers i carpetes',
 'Dades i Recuperació|CGSecurity.TestDisk|TestDisk i PhotoRec|Recuperació de particions i fitxers',
 'Seguretat|KeePassXCTeam.KeePassXC|KeePassXC|Gestor de contrasenyes',
 'Dades i Cloud|dbeaver.dbeaver|DBeaver|Client de bases de dades',
 'Dades i Cloud|Rclone.Rclone|rclone|Sincronització amb el núvol (consola)',
 'Dades i Cloud|Microsoft.AzureCLI|Azure CLI|Gestió d Azure (consola)',
 'Dades i Cloud|Python.Python.3.12|Python 3.12|Llenguatge de scripting',
 'Dades i Cloud|jqlang.jq|jq|Processador de JSON (consola)',
 'Utilitats|SumatraPDF.SumatraPDF|SumatraPDF|Visor de PDF lleuger',
 'Utilitats|ShareX.ShareX|ShareX|Captures per documentar'
)

# --- 1b. Registre: 'E\' = HKCU\Software\Microsoft\Windows\CurrentVersion\ ;  Clau | Valor | Dada (DWORD) ---
$RegRendiment = @(
 'E\Explorer\VisualEffects|VisualFXSetting|2',
 'E\Themes\Personalize|EnableTransparency|0',
 'E\Explorer\Advanced|TaskbarAnimations|0',
 'E\BackgroundAccessApplications|GlobalUserDisabled|1',
 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem|LongPathsEnabled|1'
)
$RegAparenca = @(
 'E\Themes\Personalize|AppsUseLightTheme|0',
 'E\Themes\Personalize|SystemUsesLightTheme|0',
 'E\Explorer\Wallpapers|BackgroundType|1',
 'E\Explorer\Advanced|HideFileExt|0',
 'E\Explorer\Advanced|Hidden|1',
 'E\Explorer\Advanced|LaunchTo|1',
 'E\Explorer\Advanced|UseCompactMode|1',
 'E\Explorer\Advanced|TaskbarAl|0',
 'E\Explorer\Advanced|ShowTaskViewButton|0',
 'E\Explorer\Advanced|ShowCopilotButton|0',
 'E\Explorer\Advanced|TaskbarMn|0',
 'E\Explorer\Advanced|ShowSecondsInSystemClock|1',
 'E\Search|SearchboxTaskbarMode|0',
 'E\Explorer\HideDesktopIcons\NewStartPanel|{20D04FE0-3AEA-1069-A2D8-08002B30309D}|0',
 'E\Explorer\HideDesktopIcons\NewStartPanel|{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}|0'
)
$RegPrivacitat = @(
 'E\Explorer\Advanced|Start_TrackDocs|0',
 'E\Explorer\Advanced|Start_IrisRecommendations|0',
 'E\Explorer\Advanced|Start_AccountNotifications|0',
 'E\SearchSettings|IsDynamicSearchBoxEnabled|0',
 'E\ContentDeliveryManager|SilentInstalledAppsEnabled|0',
 'E\ContentDeliveryManager|SystemPaneSuggestionsEnabled|0',
 'E\ContentDeliveryManager|SoftLandingEnabled|0',
 'E\ContentDeliveryManager|RotatingLockScreenEnabled|0',
 'E\ContentDeliveryManager|SubscribedContent-338387Enabled|0',
 'E\ContentDeliveryManager|SubscribedContent-338388Enabled|0',
 'E\ContentDeliveryManager|SubscribedContent-338389Enabled|0',
 'E\ContentDeliveryManager|SubscribedContent-310093Enabled|0',
 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent|DisableWindowsConsumerFeatures|1',
 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection|AllowTelemetry|0'
)

# --- 1c. Apps de Windows que sobren ---
$global:Bloat = @('MicrosoftWindows.Client.WebExperience','Microsoft.BingNews','Microsoft.BingWeather','Microsoft.GamingApp','Microsoft.XboxGamingOverlay',
 'Microsoft.MicrosoftSolitaireCollection','Clipchamp.Clipchamp','Microsoft.WindowsFeedbackHub','Microsoft.GetHelp',
 'Microsoft.Todos','Microsoft.ZuneMusic','Microsoft.ZuneVideo','Microsoft.YourPhone')

# --- 1d. Dreceres a l'escriptori:  Carpeta | Patró (nom al menú Inici, '=' camí directe, 'exe:' cerca a winget) | Nom | Comentari ---
$global:Dreceres = @(
 '01 Editors|Notepad++|Notepad++|Editor de text per a logs i configs',
 '01 Editors|gVim|Vim|Editor de text avançat',
 '02 Consola|cmd:pwsh|PowerShell 7|Shell moderna i scripts',
 '02 Consola|=%LOCALAPPDATA%\Microsoft\WindowsApps\wt.exe|Windows Terminal|Terminal amb pestanyes',
 '02 Consola|Git Bash|Git Bash|Comandes tipus Linux',
 '03 Xarxa|Advanced IP Scanner|Advanced IP Scanner|Escaneig de Xarxa',
 '03 Xarxa|Wireshark|Wireshark|Captura i anàlisi de paquets',
 '03 Xarxa|WireGuard|WireGuard|Client VPN',
 '04 Accés Remot|PuTTY|PuTTY|Client SSH i serial',
 '04 Accés Remot|WinSCP|WinSCP|Transferència SFTP i SCP',
 '04 Accés Remot|FileZilla|FileZilla|Client FTP i SFTP',
 '04 Accés Remot|mRemoteNG|mRemoteNG|Connexions RDP i SSH en pestanyes',
 '04 Accés Remot|AnyDesk|AnyDesk|Suport remot als clients',
 '04 Accés Remot|RustDesk|RustDesk|Suport remot de codi obert',
 '05 Sistema|=C:\Tools\Sysinternals|Sysinternals Suite|Diagnòstic avançat del sistema',
 '05 Sistema|pf:Everything.exe|Everything|Cerca instantània de fitxers',
 '05 Sistema|exe:NirLauncher.exe|NirSoft NirLauncher|Utilitats de diagnòstic',
 '05 Sistema|7-Zip File Manager|7-Zip|Compressor i descompressor',
 '06 Dades i Recuperació|HxD|HxD|Editor hexadecimal',
 '06 Dades i Recuperació|WinMerge|WinMerge|Comparador de fitxers i carpetes',
 '06 Dades i Recuperació|exe:testdisk_win.exe|TestDisk|Recuperació de particions',
 '06 Dades i Recuperació|exe:qphotorec_win.exe|PhotoRec|Recuperació de fitxers esborrats',
 '07 Seguretat|KeePassXC|KeePassXC|Gestor de contrasenyes',
 '08 Dades i Cloud|DBeaver|DBeaver|Client de bases de dades',
 '08 Dades i Cloud|Python 3.12|Python 3.12|Consola de Python',
 '09 Admin Windows|Active Directory Users and Computers|AD Users and Computers|Usuaris i equips del domini',
 '09 Admin Windows|Group Policy Management|Group Policy Management|Polítiques de grup',
 '09 Admin Windows|DNS|DNS Manager|Gestió de DNS',
 '10 Utilitats|pf:SumatraPDF.exe|SumatraPDF|Visor de PDF lleuger',
 '10 Utilitats|ShareX|ShareX|Captures per documentar',
 '11 Navegadors|Firefox|Firefox|Navegador de codi obert',
 '11 Navegadors|Google Chrome|Google Chrome|Navegador de Google',
 '11 Navegadors|Brave|Brave|Navegador centrat en la privacitat'
)

# ---------------------------------------------------------------------
# 2. ITEMS (llista única que fan servir el menú i el motor)
# ---------------------------------------------------------------------
# Test = diu si està fet | Run = ho aplica | Undo = ho desfà (rep l'estat original desat) | Save = desa l'estat original abans d'aplicar
function Nou-Item($Seccio, $Grup, $Nom, $Kind, $Data, $Test = $null, $Run = $null, $Undo = $null, $Save = $null) {
    [pscustomobject]@{ Seccio = $Seccio; Grup = $Grup; Nom = $Nom; Kind = $Kind; Data = $Data; Test = $Test; Run = $Run; Undo = $Undo; Save = $Save }
}
$global:Items = @()

# --- Secció "Programes" ---
foreach ($l in $global:AppsData) {
    $f = $l -split '\|'
    $global:Items += Nou-Item 'Programes' $f[0] "$($f[2]) - $($f[3])" 'app' $f[1]
}

# --- Secció "Components" (Windows, PATH, Sysinternals) ---
$global:Items += Nou-Item 'Components' 'Scripts' 'Permetre scripts .ps1 (RemoteSigned)' 'custom' $null `
    { (Get-ExecutionPolicy -Scope LocalMachine) -eq 'RemoteSigned' } `
    { Set-ExecutionPolicy RemoteSigned -Scope LocalMachine -Force -EA SilentlyContinue } `
    { param($e) $v = 'Restricted'; if ($e -and $e.Pol) { $v = $e.Pol }; Set-ExecutionPolicy $v -Scope LocalMachine -Force -EA SilentlyContinue } `
    { @{ Pol = [string](Get-ExecutionPolicy -Scope LocalMachine) } }

$global:Items += Nou-Item 'Components' 'Sistema' 'Sysinternals Suite (a C:\Tools\Sysinternals)' 'custom' $null `
    { (Get-ChildItem C:\Tools\Sysinternals -Filter *.exe -EA 0 | Measure-Object).Count -ge 10 } `
    {
        # El paquet de winget té un hash que sovint no quadra: es baixa directament de Microsoft
        $a = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { '-ARM64' } else { '' }
        New-Item -ItemType Directory C:\Tools\Sysinternals -Force | Out-Null
        $z = "$env:TEMP\si.zip"
        Invoke-WebRequest "https://download.sysinternals.com/files/SysinternalsSuite$a.zip" -OutFile $z -EA Stop
        Expand-Archive $z C:\Tools\Sysinternals -Force
    } `
    { Remove-Item C:\Tools\Sysinternals -Recurse -Force -EA SilentlyContinue }

$global:Items += Nou-Item 'Components' 'Sistema' 'PATH: C:\Tools\Sysinternals i C:\Tools\Scripts' 'custom' $null `
    { $m = [Environment]::GetEnvironmentVariable('Path','Machine') -split ';'; ($m -contains 'C:\Tools\Sysinternals') -and ($m -contains 'C:\Tools\Scripts') } `
    {
        $m = [Environment]::GetEnvironmentVariable('Path','Machine')
        foreach ($d in 'C:\Tools\Sysinternals','C:\Tools\Scripts') { if (($m -split ';') -notcontains $d) { $m += ';' + $d } }
        [Environment]::SetEnvironmentVariable('Path', $m, 'Machine')
    } `
    {
        $m = [Environment]::GetEnvironmentVariable('Path','Machine') -split ';' | Where-Object { $_ -and $_ -ne 'C:\Tools\Sysinternals' -and $_ -ne 'C:\Tools\Scripts' }
        [Environment]::SetEnvironmentVariable('Path', ($m -join ';'), 'Machine')
    }

$global:Items += Nou-Item 'Components' 'Windows' 'Client OpenSSH (ssh, scp)' 'cap' 'OpenSSH.Client~~~~0.0.1.0'
$global:Items += Nou-Item 'Components' 'Windows' 'RSAT: Active Directory' 'cap' 'Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0'
$global:Items += Nou-Item 'Components' 'Windows' 'RSAT: DNS' 'cap' 'Rsat.Dns.Tools~~~~0.0.1.0'
$global:Items += Nou-Item 'Components' 'Windows' 'RSAT: Directiva de grup (GPO)' 'cap' 'Rsat.GroupPolicy.Management.Tools~~~~0.0.1.0'

# --- Secció "Configuració" ---
$global:Items += Nou-Item 'Configuració' 'Rendiment' 'Pla d''energia alt rendiment, sense suspendre ni hibernar' 'custom' $null `
    { [bool]((powercfg /getactivescheme) -match '8c5e7fda') } `
    { powercfg /setactive SCHEME_MIN; powercfg /change monitor-timeout-ac 0; powercfg /change standby-timeout-ac 0; powercfg /change disk-timeout-ac 0; powercfg /h off } `
    {
        param($e)   # sense estat original: pla "Equilibrat" i temps habituals de Windows
        $g = 'SCHEME_BALANCED'; if ($e -and $e.Scheme) { $g = $e.Scheme }
        powercfg /setactive $g
        powercfg /change monitor-timeout-ac 10; powercfg /change standby-timeout-ac 30; powercfg /change disk-timeout-ac 20
        if ((-not $e) -or $e.Hib) { powercfg /h on }
    } `
    {
        $g = [regex]::Match((powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}').Value
        $h = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -EA 0).HibernateEnabled
        @{ Scheme = $g; Hib = [bool]$h }
    }

$global:Items += Nou-Item 'Configuració' 'Rendiment' 'Zona horària Madrid' 'custom' $null `
    { (Get-TimeZone).Id -eq 'Romance Standard Time' } `
    { Set-TimeZone 'Romance Standard Time' -EA Stop } `
    { param($e) if ($e -and $e.Id) { Set-TimeZone $e.Id -EA Stop } else { Write-Host '   (no es coneix la zona anterior: es deixa com està)' } } `
    { @{ Id = (Get-TimeZone).Id } }

$global:Items += Nou-Item 'Configuració' 'Rendiment' 'Serveis fora: SysMain, DiagTrack, WSearch' 'custom' $null `
    { -not (@('SysMain','DiagTrack','WSearch') | Where-Object { (Get-Service $_ -EA 0).StartType -ne 'Disabled' }) } `
    { foreach ($n in 'SysMain','DiagTrack','WSearch') { Stop-Service $n -Force -EA SilentlyContinue; Set-Service $n -StartupType Disabled } } `
    {
        param($e)   # sense estat original: Automàtic (valor per defecte de Windows)
        foreach ($n in 'SysMain','DiagTrack','WSearch') {
            $t = 'Automatic'; if ($e -and $e.Serveis -and $e.Serveis[$n]) { $t = $e.Serveis[$n] }
            if ($t -eq 'AutomaticDelayedStart') { $t = 'Automatic' }
            Set-Service $n -StartupType $t -EA SilentlyContinue
            if ($t -eq 'Automatic') { Start-Service $n -EA SilentlyContinue }
        }
    } `
    { $h = @{}; foreach ($n in 'SysMain','DiagTrack','WSearch') { $h[$n] = [string](Get-Service $n -EA 0).StartType }; @{ Serveis = $h } }

$global:Items += Nou-Item 'Configuració' 'Rendiment' 'Efectes visuals mínims, rutes llargues, sense apps en segon pla' 'reg' $RegRendiment
$global:Items += Nou-Item 'Configuració' 'Aparença' 'Mode fosc, barra a l''esquerra, extensions i ocults visibles' 'reg' $RegAparenca

$global:Items += Nou-Item 'Configuració' 'Aparença' 'Fons de pantalla negre sòlid' 'custom' $null `
    { ((Get-ItemProperty 'HKCU:\Control Panel\Colors' -EA 0).Background -eq '0 0 0') -and -not (Get-ItemProperty 'HKCU:\Control Panel\Desktop' -EA 0).Wallpaper } `
    {
        Set-ItemProperty 'HKCU:\Control Panel\Colors' -Name Background -Value '0 0 0'
        Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name Wallpaper -Value ''
        rundll32.exe user32.dll,UpdatePerUserSystemParameters 1,True
    } `
    {
        param($e)   # sense estat original: fons per defecte de Windows 11
        $wp = 'C:\Windows\Web\Wallpaper\Windows\img0.jpg'; if ($e -and $e.Wp) { $wp = $e.Wp }
        $bg = '0 0 0'; if ($e -and $e.Bg) { $bg = $e.Bg }
        Set-ItemProperty 'HKCU:\Control Panel\Colors' -Name Background -Value $bg
        Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name Wallpaper -Value $wp
        rundll32.exe user32.dll,UpdatePerUserSystemParameters 1,True
    } `
    { @{ Bg = (Get-ItemProperty 'HKCU:\Control Panel\Colors' -EA 0).Background; Wp = (Get-ItemProperty 'HKCU:\Control Panel\Desktop' -EA 0).Wallpaper } }

$global:Items += Nou-Item 'Configuració' 'Aparença' 'Menú contextual clàssic (Windows 10)' 'custom' $null `
    { Test-Path -LiteralPath 'Registry::HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' } `
    { reg add 'HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' /ve /f } `
    { Remove-Item -LiteralPath 'Registry::HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' -Recurse -Force -EA SilentlyContinue }

$global:Items += Nou-Item 'Configuració' 'Privacitat' 'Sense widgets/notícies/temps, suggeriments, anuncis ni telemetria' 'reg' $RegPrivacitat

$global:Items += Nou-Item 'Configuració' 'Neteja' 'Apps de Windows innecessàries fora (Widgets, Xbox, Bing, Solitaire...)' 'custom' $null `
    { $n = (Get-AppxPackage -AllUsers -EA 0).Name; -not ($global:Bloat | Where-Object { $n -contains $_ }) } `
    { foreach ($b in $global:Bloat) { Get-AppxPackage -AllUsers $b -EA 0 | Remove-AppxPackage -AllUsers -EA 0 } } `
    { Write-Host '   No es pot desfer per script: les apps eliminades es poden tornar a baixar de la Microsoft Store.' -ForegroundColor Yellow }

$global:Items += Nou-Item 'Configuració' 'Escriptori' 'Carpetes i accessos directes a l''escriptori' 'custom' $null `
    {
        $d = [Environment]::GetFolderPath('Desktop'); $n = 0
        foreach ($l in $global:Dreceres) { $f = $l -split '\|'; if (Test-Path -LiteralPath "$d\$($f[0])\$($f[2]) - $($f[3]).lnk") { $n++ } }
        if ($n -eq $global:Dreceres.Count) { 'ok' } elseif ($n -gt 0) { 'part' } else { 'no' }
    } `
    {
        $d = [Environment]::GetFolderPath('Desktop'); $w = New-Object -ComObject WScript.Shell
        $lnks = Get-ChildItem "$env:ProgramData\Microsoft\Windows\Start Menu\Programs","$env:APPDATA\Microsoft\Windows\Start Menu\Programs" -Recurse -Filter *.lnk -EA 0
        $pk = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages","$env:ProgramFiles\WinGet\Packages"
        foreach ($line in $global:Dreceres) {
            $f = $line -split '\|'; $t = $null
            if ($f[1] -like '=*')        { $t = [Environment]::ExpandEnvironmentVariables($f[1].Substring(1)) }
            elseif ($f[1] -like 'cmd:*') { $t = (Get-Command $f[1].Substring(4) -EA 0 | Select-Object -First 1).Source }
            elseif ($f[1] -like 'pf:*')  { $t = (Get-ChildItem $env:ProgramFiles,${env:ProgramFiles(x86)},$env:LOCALAPPDATA,"$env:LOCALAPPDATA\Programs" -Recurse -Depth 2 -Filter $f[1].Substring(3) -EA 0 | Select-Object -First 1).FullName }
            elseif ($f[1] -like 'exe:*') { $t = (Get-ChildItem $pk -Recurse -Filter $f[1].Substring(4) -EA 0 | Select-Object -First 1).FullName }
            else                         { $t = ($lnks | Where-Object BaseName -like "*$($f[1])*" | Sort-Object { $_.BaseName.Length } | Select-Object -First 1).FullName }
            if ($t -and (Test-Path -LiteralPath $t)) {
                $g = Join-Path $d $f[0]; New-Item -ItemType Directory $g -Force | Out-Null
                $n = "$g\$($f[2]) - $($f[3]).lnk"
                if ($t -like '*.lnk') { Copy-Item -LiteralPath $t -Destination $n -Force }
                else { $s = $w.CreateShortcut($n); $s.TargetPath = $t; $s.Save() }
                Write-Host "   OK  $($f[0]) \ $($f[2])" -ForegroundColor DarkGray
            } else { Write-Host "   --  no trobat: $($f[2])  (no instal·lat?)" -ForegroundColor DarkYellow }
        }
    } `
    {
        # Només s'esborren els accessos directes que ha creat el script (i les carpetes si queden buides)
        $d = [Environment]::GetFolderPath('Desktop')
        foreach ($l in $global:Dreceres) { $f = $l -split '\|'; Remove-Item -LiteralPath "$d\$($f[0])\$($f[2]) - $($f[3]).lnk" -Force -EA SilentlyContinue }
        foreach ($g in ($global:Dreceres | ForEach-Object { ($_ -split '\|')[0] } | Sort-Object -Unique)) {
            $pp = "$d\$g"
            if ((Test-Path -LiteralPath $pp) -and -not (Get-ChildItem -LiteralPath $pp -Force -EA 0)) { Remove-Item -LiteralPath $pp -Force -EA SilentlyContinue }
        }
    }

# ---------------------------------------------------------------------
# 3. MOTOR
# ---------------------------------------------------------------------

# Historial: l'estat ORIGINAL de cada ítem es desa la primera vegada que s'aplica (C:\Tools\win-setup-estat.xml)
$global:EstatFitxer = 'C:\Tools\win-setup-estat.xml'
$global:Estat = @{}
if (Test-Path $global:EstatFitxer) { try { $global:Estat = Import-Clixml $global:EstatFitxer } catch { $global:Estat = @{} } }
function Save-Estat { $global:Estat | Export-Clixml $global:EstatFitxer }

# Estat de winget i de les característiques de Windows (es llegeix un cop, és lent)
function Refresh-Winget {
    $f = "$env:TEMP\ws-export.json"; Remove-Item $f -EA 0
    winget export -o $f --accept-source-agreements 2>&1 | Out-Null
    if (Test-Path $f) { $global:InstIds = @((Get-Content $f -Raw | ConvertFrom-Json).Sources.Packages.PackageIdentifier) }
    else { $global:InstIds = $null }   # si falla, es consulta programa a programa
}
function Refresh-Caps {
    $c = @('OpenSSH.Client*','Rsat.*' | ForEach-Object { Get-WindowsCapability -Online -Name $_ -EA 0 })
    $global:CapsOk   = @($c | Where-Object State -eq 'Installed'      | ForEach-Object Name)
    $global:CapsPend = @($c | Where-Object State -eq 'InstallPending' | ForEach-Object Name)   # instal·lat però cal reiniciar
}
function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
}

# Comprova una clau 'Clau|Valor|Dada'
function Reg-Ok($s) {
    $p = ($s -replace '^E\\', $global:HKE) -split '\|'
    try { $v = Get-ItemPropertyValue -LiteralPath ('Registry::' + $p[0]) -Name $p[1] -EA Stop } catch { return $false }
    return ($v -eq [int]$p[2])
}

# Test-It -> 'ok' (fet), 'part' (parcial) o 'no' (pendent)
function Test-It($it) {
    switch ($it.Kind) {
        'app' {
            if ($null -eq $global:InstIds) {
                winget list --id $it.Data -e --accept-source-agreements 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) { return 'ok' } else { return 'no' }
            }
            if ($global:InstIds -contains $it.Data) { return 'ok' } else { return 'no' }
        }
        'cap' {
            if ($global:CapsOk -contains $it.Data) { return 'ok' }
            if ($global:CapsPend -contains $it.Data) { return 'part' }   # pendent de reinici
            return 'no'
        }
        'reg' {
            $n = 0; foreach ($s in $it.Data) { if (Reg-Ok $s) { $n++ } }
            if ($n -eq $it.Data.Count) { return 'ok' } elseif ($n -gt 0) { return 'part' } else { return 'no' }
        }
        'custom' {
            $r = & $it.Test
            if (($r -is [string]) -and ($r -in 'ok','part','no')) { return $r } elseif ($r) { return 'ok' } else { return 'no' }
        }
    }
}

# Run-It: aplica un ítem i en mostra el resultat (sempre en verbose, per depurar)
function Run-It($it) {
    Write-Host "`n>> $($it.Nom)" -ForegroundColor Cyan
    # Primer cop que s'aplica: es desa com estava. Si ja estava fet abans de tenir historial, es marca com a desconegut.
    if (-not $global:Estat.ContainsKey($it.Nom)) {
        if ((Test-It $it) -eq 'no') { $global:Estat[$it.Nom] = Save-It $it } else { $global:Estat[$it.Nom] = @{ Desconegut = $true } }
        Save-Estat
    }
    try {
        switch ($it.Kind) {
            'app' {
                winget install --id $it.Data -e -s winget --silent --accept-package-agreements --accept-source-agreements | Out-Host
                foreach ($arch in 'x64','x86') {
                    winget list --id $it.Data -e --accept-source-agreements 2>$null | Out-Null
                    if ($LASTEXITCODE -eq 0) { break }
                    Write-Host "   >> reintent amb --architecture $arch" -ForegroundColor Yellow
                    winget install --id $it.Data -e -s winget --architecture $arch --silent --accept-package-agreements --accept-source-agreements | Out-Host
                }
                winget list --id $it.Data -e --accept-source-agreements 2>$null | Out-Null
                if ($LASTEXITCODE -ne 0) { Write-Host "   >> winget search $($it.Data):" -ForegroundColor Yellow; winget search $it.Data --accept-source-agreements | Out-Host }
            }
            'cap' { Add-WindowsCapability -Online -Name $it.Data -EA Stop | Out-Host }
            'reg' {
                foreach ($s in $it.Data) {
                    $p = ($s -replace '^E\\', $global:HKE) -split '\|'
                    try {
                        $k = 'Registry::' + $p[0]
                        if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force -EA Stop | Out-Null }
                        New-ItemProperty -LiteralPath $k -Name $p[1] -Value ([int]$p[2]) -PropertyType DWord -Force -EA Stop | Out-Null
                        Write-Host "   $($p[1]) = $($p[2])" -ForegroundColor DarkGray
                    } catch { Write-Host "   ERR $($p[0])\$($p[1]): $($_.Exception.Message)" -ForegroundColor Red }
                }
            }
            'custom' { & $it.Run | Out-Host }
        }
    } catch { Write-Host "   ERROR: $($_.Exception.Message)" -ForegroundColor Red }
    if ($it.Kind -eq 'app') { Refresh-Winget }
    if ($it.Kind -eq 'cap') { Refresh-Caps }
    Refresh-Path
    if ($it.Seccio -eq 'Configuració') { $global:NeedExplorer = $true }
    $r = Test-It $it
    $global:Res[$it.Nom] = $r
    switch ($r) {
        'ok'    { Write-Host "   [OK]   $($it.Nom)" -ForegroundColor Green }
        'part'  { Write-Host "   [PART] $($it.Nom)  (alguna clau/element no s'ha pogut aplicar)" -ForegroundColor Yellow }
        default { Write-Host "   [ERR]  $($it.Nom)  (mira el missatge de dalt)" -ForegroundColor Red }
    }
}

# ---------------------------------------------------------------------
# 4. MENÚ
# ---------------------------------------------------------------------

# Mostra els ítems d'una secció amb l'estat. Retorna la llista (per poder triar per número).
function Show-Llista($seccio) {
    $l = @($global:Items | Where-Object Seccio -eq $seccio)
    $i = 0; $grup = ''
    foreach ($it in $l) {
        $i++
        if ($it.Grup -ne $grup) { $grup = $it.Grup; Write-Host "  -- $grup" -ForegroundColor DarkCyan }
        $s = Test-It $it
        $m = '[ ]'; $c = 'Red'
        if ($s -eq 'ok')   { $m = '[X]'; $c = 'Green' }
        if ($s -eq 'part') { $m = '[~]'; $c = 'Yellow' }
        Write-Host ('  {0,2}) {1} {2}' -f $i, $m, $it.Nom) -ForegroundColor $c
    }
    return ,$l
}

# Converteix "1,3,5-8" en una llista de números
function Parse-Sel($txt, $max) {
    $r = @()
    foreach ($tok in ($txt -split '[,\s]+')) {
        if ($tok -match '^(\d+)-(\d+)$') { $r += ([int]$Matches[1])..([int]$Matches[2]) }
        elseif ($tok -match '^\d+$')     { $r += [int]$tok }
    }
    return @($r | Where-Object { $_ -ge 1 -and $_ -le $max } | Sort-Object -Unique)
}

# Menú d'una secció: llista, tria i aplica. Torna a mostrar la llista actualitzada.
function Menu-Seccio($seccio, $titol) {
    while ($true) {
        Write-Host "`n=== $titol ===" -ForegroundColor Cyan
        $l = Show-Llista $seccio
        $txt = Read-Host "`nNúmeros (1,3,5-8)  |  t = tots els pendents  |  a = tots  |  Enter = tornar"
        if ([string]::IsNullOrWhiteSpace($txt)) { return }
        if ($txt -eq 't')     { $sel = @($l | Where-Object { (Test-It $_) -ne 'ok' }) }
        elseif ($txt -eq 'a') { $sel = @($l) }
        else                  { $sel = @(Parse-Sel $txt $l.Count | ForEach-Object { $l[$_ - 1] }) }
        foreach ($it in $sel) { Run-It $it }
    }
}

# Informe: percentatge segons l'estat REAL (torna a comprovar-ho tot) i el desa a C:\Tools\Informe-Setup.txt
function Mostra-Informe {
    $tot = 0; $ok = 0; $linies = @(); $pend = @()
    foreach ($it in $global:Items) {
        $s = Test-It $it; $tot++       # una sola comprovació per ítem (alguns tests són lents)
        if ($s -eq 'ok') { $ok++ } else { $pend += "$($it.Seccio) / $($it.Nom)" }
        $linies += ('[{0}] {1} / {2}' -f $(if ($s -eq 'ok') { 'OK ' } elseif ($s -eq 'part') { '~  ' } else { 'ERR' }), $it.Seccio, $it.Nom)
    }
    $pc = [math]::Round(100 * $ok / $tot); $col = if ($pc -eq 100) { 'Green' } else { 'Yellow' }
    $linies | Out-File C:\Tools\Informe-Setup.txt -Encoding utf8
    Write-Host "`n================ INFORME ================" -ForegroundColor $col
    Write-Host "  $pc% completat  ($ok de $tot ítems correctes)" -ForegroundColor $col
    foreach ($p in $pend) { Write-Host "  PENDENT: $p" -ForegroundColor Red }
    Write-Host '  Informe complet: C:\Tools\Informe-Setup.txt'
}

function Mostra-Estat {
    foreach ($s in 'Programes','Components','Configuració') {
        $l = @($global:Items | Where-Object Seccio -eq $s)
        $ok = @($l | Where-Object { (Test-It $_) -eq 'ok' }).Count
        Write-Host "`n=== $s  ($ok/$($l.Count)) ===" -ForegroundColor Cyan
        [void](Show-Llista $s)
    }
    Mostra-Informe
}

function Fes-Tot {
    foreach ($it in @($global:Items | Where-Object { (Test-It $_) -ne 'ok' })) { Run-It $it }
    Mostra-Informe
}

# Save-It: llegeix com està ara l'ítem (abans d'aplicar-lo)
function Save-It($it) {
    switch ($it.Kind) {
        'app'    { return @{ Abans = $false } }
        'cap'    { return @{ Abans = $false } }
        'reg'    {
            $l = @()
            foreach ($s in $it.Data) {
                $p = ($s -replace '^E\\', $global:HKE) -split '\|'
                $ex = $true; $v = $null
                try { $v = Get-ItemPropertyValue -LiteralPath ('Registry::' + $p[0]) -Name $p[1] -EA Stop } catch { $ex = $false }
                $l += @{ K = $p[0]; N = $p[1]; Ex = $ex; V = $v }
            }
            return @{ Valors = $l }
        }
        'custom' { if ($it.Save) { return (& $it.Save) } else { return @{} } }
    }
}

# Undo-It: desfà un ítem amb l'estat original desat (o, si no es coneix, amb els valors per defecte de Windows)
function Undo-It($it) {
    Write-Host "`n<< Desfent: $($it.Nom)" -ForegroundColor Magenta
    $saved = $global:Estat[$it.Nom]
    if ($saved -and $saved.Desconegut) { $saved = $null }
    try {
        switch ($it.Kind) {
            'app'    { winget uninstall --id $it.Data -e --silent --accept-source-agreements | Out-Host }
            'cap'    { Remove-WindowsCapability -Online -Name $it.Data -EA Stop | Out-Host }
            'reg'    {
                if ($saved -and $saved.Valors) {
                    foreach ($v in $saved.Valors) {
                        $k = 'Registry::' + $v.K
                        if ($v.Ex) { New-ItemProperty -LiteralPath $k -Name $v.N -Value $v.V -PropertyType DWord -Force -EA SilentlyContinue | Out-Null; Write-Host "   $($v.N) restaurat a $($v.V)" -ForegroundColor DarkGray }
                        else       { Remove-ItemProperty -LiteralPath $k -Name $v.N -Force -EA SilentlyContinue; Write-Host "   $($v.N) eliminat (no existia abans)" -ForegroundColor DarkGray }
                    }
                } else {
                    foreach ($s in $it.Data) {
                        $p = ($s -replace '^E\\', $global:HKE) -split '\|'
                        Remove-ItemProperty -LiteralPath ('Registry::' + $p[0]) -Name $p[1] -Force -EA SilentlyContinue
                        Write-Host "   $($p[1]) eliminat (valor per defecte de Windows)" -ForegroundColor DarkGray
                    }
                }
            }
            'custom' { if ($it.Undo) { & $it.Undo $saved | Out-Host } }
        }
    } catch { Write-Host "   ERROR: $($_.Exception.Message)" -ForegroundColor Red }
    if ($it.Kind -eq 'app') { Refresh-Winget }
    if ($it.Kind -eq 'cap') { Refresh-Caps }
    Refresh-Path
    if ($it.Seccio -eq 'Configuració') { $global:NeedExplorer = $true }
    if ((Test-It $it) -eq 'no') {
        $global:Estat.Remove($it.Nom); Save-Estat
        Write-Host "   [DESFET] $($it.Nom)" -ForegroundColor Green
    } else {
        Write-Host "   [NO DESFET] $($it.Nom)  (no és reversible per script, o cal reiniciar)" -ForegroundColor Yellow
    }
}

# Menú Desfer: només llista el que està fet o a mitges, demana confirmació i ho desfà en ordre invers
function Menu-Desfer {
    Write-Host "`n=== DESFER (rollback) ===" -ForegroundColor Magenta
    Write-Host '  Es desfà en ordre invers: configuració, components i programes. Windows Update i les apps eliminades de Windows no es poden desfer.' -ForegroundColor DarkGray
    $l = @($global:Items | Where-Object { (Test-It $_) -ne 'no' })
    if ($l.Count -eq 0) { Write-Host '  No hi ha res per desfer.' -ForegroundColor Green; return }
    $i = 0
    foreach ($it in $l) {
        $i++; $nota = ''
        $sv = $global:Estat[$it.Nom]
        if ($sv -and $sv.Desconegut) { $nota = '   (ja hi era abans o d''una execució anterior)' }
        Write-Host ('  {0,2}) {1} / {2}{3}' -f $i, $it.Seccio, $it.Nom, $nota) -ForegroundColor Yellow
    }
    $txt = Read-Host "`nNúmeros (1,3,5-8)  |  a = tot  |  Enter = tornar"
    if ([string]::IsNullOrWhiteSpace($txt)) { return }
    if ($txt -eq 'a') { $sel = @($l) } else { $sel = @(Parse-Sel $txt $l.Count | ForEach-Object { $l[$_ - 1] }) }
    if ($sel.Count -eq 0) { return }
    Write-Host "`n  Es desfaran $($sel.Count) ítems." -ForegroundColor Magenta
    if ((Read-Host '  Escriu SI (en majúscules) per confirmar') -cne 'SI') { Write-Host '  Cancel·lat.'; return }
    [array]::Reverse($sel)
    foreach ($it in $sel) { Undo-It $it }
    Write-Host "`n  Fet. Reinicia l'equip per acabar de desfer-ho tot (RSAT, serveis, PATH)." -ForegroundColor Cyan
}

# Actualitza TOT: programes de tercers (winget) + Windows Update (mòdul PSWindowsUpdate).
# No pregunta res: es pot executar tants cops com es vulgui.
function Fes-Updates {
    Write-Host "`n=============== ACTUALITZACIONS ===============" -ForegroundColor Cyan

    # 1) Programes de tercers amb winget
    Write-Host "`n>> winget: programes amb actualització disponible" -ForegroundColor Cyan
    winget upgrade --accept-source-agreements | Out-Host
    Write-Host "`n>> winget upgrade --all" -ForegroundColor Cyan
    # Paquets que fallen a proposit en aquest equip (guest agent de QEMU/UTM: MSI x64 que falla a ARM): es pinegen i winget els salta
    foreach ($id in 'SoftwareFreedomConservancy.QEMUGuestAgent') { winget pin add --id $id -e --accept-source-agreements 2>&1 | Out-Null }
    winget upgrade --all --silent --accept-package-agreements --accept-source-agreements | Out-Host
    Refresh-Winget; Refresh-Path

    # 2) Windows Update (sistema, drivers, Defender...). El mòdul s'instal·la el primer cop.
    Write-Host "`n>> Windows Update" -ForegroundColor Cyan
    try {
        if (-not (Get-Module -ListAvailable -Name PSWindowsUpdate)) {
            Write-Host '   Instal·lant el mòdul PSWindowsUpdate (només el primer cop)...' -ForegroundColor DarkGray
            Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -EA Stop | Out-Null
            Install-Module PSWindowsUpdate -Force -EA Stop
        }
        Import-Module PSWindowsUpdate -EA Stop
        Get-WindowsUpdate -MicrosoftUpdate -Install -AcceptAll -IgnoreReboot -Verbose | Out-Host
        if (Get-WURebootStatus -Silent) { Write-Host "`n   [!] Cal reiniciar l'equip per acabar d'aplicar les actualitzacions." -ForegroundColor Yellow }
        else { Write-Host "`n   [OK] Windows Update al dia (no cal reiniciar)." -ForegroundColor Green }
    } catch { Write-Host "   ERROR Windows Update: $($_.Exception.Message)" -ForegroundColor Red }

    # 3) Resum: què queda per actualitzar a winget
    Write-Host "`n>> Resum winget (si diu que no troba cap paquet, és que no queda res per actualitzar)" -ForegroundColor Cyan
    winget upgrade --accept-source-agreements | Out-Host
}

# L'Explorador es reinicia només al final (aplica tema, barra, icones...)
function Aplica-Explorer {
    if ($global:NeedExplorer) { Stop-Process -Name explorer -Force -EA 0; $global:NeedExplorer = $false }
}

# ---------------------------------------------------------------------
# 5. EXECUCIÓ
# ---------------------------------------------------------------------
Write-Host 'Llegint estat (winget i característiques de Windows)...' -ForegroundColor DarkGray
Refresh-Winget; Refresh-Caps; Refresh-Path

if ($env:WS_AUTO -eq '1')      { Fes-Tot; Aplica-Explorer; return }
if ($env:WS_AUTO -eq 'update') { Fes-Updates; return }

while ($true) {
    Write-Host "`n=============== win-setup ===============" -ForegroundColor Cyan
    Write-Host '  1) Estat general (què hi ha fet i què no)'
    Write-Host '  2) Programes (winget)'
    Write-Host '  3) Components de Windows, Sysinternals i PATH'
    Write-Host '  4) Configuració (rendiment, estètica, privacitat, dreceres)'
    Write-Host '  5) Fer-ho tot (només el que falta)'
    Write-Host '  6) ACTUALITZAR-HO TOT (programes winget + Windows Update)'
    Write-Host '  7) DESFER (rollback del que ha fet el script)'
    Write-Host '  q) Sortir'
    $o = Read-Host 'Opció'
    switch ($o) {
        '1' { Mostra-Estat }
        '2' { Menu-Seccio 'Programes' 'Programes (winget)' }
        '3' { Menu-Seccio 'Components' 'Components de Windows, Sysinternals i PATH' }
        '4' { Menu-Seccio 'Configuració' 'Configuració' }
        '5' { Fes-Tot; Aplica-Explorer }
        '6' { Fes-Updates }
        '7' { Menu-Desfer; Aplica-Explorer }
        'q' { Aplica-Explorer; Write-Host 'Reinicia l''equip per aplicar-ho tot (PATH, RSAT, serveis).'; return }
    }
}
