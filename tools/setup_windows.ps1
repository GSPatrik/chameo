#Requires -Version 5.1
<#
.SYNOPSIS
  Chameo: stiahne všetko potrebné a zostaví appku pre Windows a/alebo Android.

.DESCRIPTION
  Spúšťaj dvojklikom na Nainstaluj_a_zostav.bat v hlavnom priečinku projektu.
  Dá sa spustiť opakovane – čo už je nainštalované, preskočí.

  Podľa potreby nainštaluje (najprv ukáže zoznam a opýta sa):
    - Git (cez winget), ak chýba
    - Flutter SDK, stabilnú verziu z oficiálneho archívu (overí SHA-256)
    - pre Windows: Visual Studio 2022 Build Tools s C++ a Inno Setup (cez winget)
    - pre Android: JDK 17 (Eclipse Temurin) a Android SDK command-line tools

  Potom nastaví ikony a názov, spustí testy a zostaví:
    - Windows: inštalátor Chameo-Setup-<verzia>.exe (+ priečinok s appkou)
    - Android: Chameo-<verzia>.apk, prípadne ho rovno nainštaluje do mobilu cez USB

.PARAMETER ToolsDir
  Kam uložiť nástroje. Cesta musí byť bez medzier a diakritiky.
  Príklad: Nainstaluj_a_zostav.bat -ToolsDir D:\dev
#>
param(
    [string]$ToolsDir = 'C:\src'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

$ProjectName = 'chameo'
$AppName = 'Chameo'
$Platforms = 'android,ios,windows,macos,linux'
$FlutterReleasesUrl = 'https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json'
$JdkUrl = 'https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse?project=jdk'
$AndroidRepoUrls = @(
    'https://dl.google.com/android/repository/repository2-3.xml',
    'https://dl.google.com/android/repository/repository2-1.xml'
)
$CmdlineToolsFallbackBuild = '11076708'
# Ďalšie balíky (napr. NDK) si Gradle stiahne sám pri prvom builde.
$AndroidPackages = @('platform-tools', 'platforms;android-36', 'build-tools;36.0.0')

$script:NativeExit = 0

# ---------------------------------------------------------------- pomocníci

function Write-Step([string]$Text) {
    Write-Host ''
    Write-Host "==> $Text" -ForegroundColor Cyan
}

function Write-Ok([string]$Text) { Write-Host "    $Text" -ForegroundColor Green }

function Write-Note([string]$Text) { Write-Host "    $Text" -ForegroundColor Yellow }

function Read-YesNo([string]$Question, [bool]$Default = $true) {
    $suffix = if ($Default) { '[A/n]' } else { '[a/N]' }
    while ($true) {
        $answer = (Read-Host "$Question $suffix").Trim().ToLowerInvariant()
        if ($answer -eq '') { return $Default }
        if ($answer -in @('a', 'ano', 'áno', 'y', 'yes')) { return $true }
        if ($answer -in @('n', 'nie', 'no')) { return $false }
    }
}

# Cesta len z tlačiteľných ASCII znakov, bez medzier (Gradle a CMake majú
# na Windows problém s diakritikou v ceste).
function Test-SafePath([string]$Path) {
    if (-not $Path) { return $false }
    return [bool]($Path -match '^[A-Za-z]:\\[\x21-\x7E]*$')
}

# Spustí externý program priamo v tejto konzole (vidno priebeh a dajú sa
# potvrdiť otázky) a počká len na neho – nie na démony, ktoré po sebe nechá
# bežať (adb, Gradle). Pri chybe skončí, ak nie je -AllowFail.
# Argumenty nesmú obsahovať medzery (všetky cesty tu sú bez medzier).
function Invoke-Native {
    param(
        [Parameter(Mandatory = $true)][string]$Exe,
        [string[]]$Arguments = @(),
        [switch]$AllowFail
    )
    $startArgs = @{ FilePath = $Exe; NoNewWindow = $true; PassThru = $true }
    if ($Arguments.Count -gt 0) { $startArgs.ArgumentList = $Arguments }
    $process = Start-Process @startArgs
    $null = $process.Handle  # bez toho Windows PowerShell niekedy nevráti ExitCode
    $process.WaitForExit()
    $script:NativeExit = $process.ExitCode
    if ($script:NativeExit -ne 0 -and -not $AllowFail) {
        $name = Split-Path -Leaf $Exe
        throw "Príkaz zlyhal (kód $($script:NativeExit)): $name $($Arguments -join ' ')"
    }
}

function Get-File([string]$Url, [string]$OutFile) {
    Write-Host "    sťahujem $Url"
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (Test-Path $curl) {
        Invoke-Native $curl @('-L', '--fail', '--retry', '3', '--progress-bar', '-o', $OutFile, $Url) -AllowFail
        if ($script:NativeExit -ne 0) { throw "Sťahovanie zlyhalo: $Url" }
    }
    else {
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
    }
}

function Expand-Zip([string]$Zip, [string]$Destination) {
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    if (Test-Path $tar) {
        Invoke-Native $tar @('-xf', $Zip, '-C', $Destination) -AllowFail
        if ($script:NativeExit -ne 0) { throw "Rozbalenie zlyhalo: $Zip" }
    }
    else {
        Expand-Archive -Path $Zip -DestinationPath $Destination -Force
    }
}

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user"
}

function Add-UserPath([string]$Dir) {
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $user) { $user = '' }
    $parts = @($user.Split(';') | Where-Object { $_ -ne '' })
    if ($parts -notcontains $Dir) {
        $newPath = (@($Dir) + $parts) -join ';'
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
    }
    if (@($env:Path.Split(';')) -notcontains $Dir) { $env:Path = "$Dir;$env:Path" }
}

function Set-UserEnv([string]$Name, [string]$Value) {
    [Environment]::SetEnvironmentVariable($Name, $Value, 'User')
    Set-Item -Path "Env:$Name" -Value $Value
}

function Install-WithWinget([string]$Id, [string[]]$Extra = @()) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "Chýba winget (App Installer z Microsoft Store). Nainštaluj ho, alebo nainštaluj $Id ručne, a spusti skript znova."
    }
    $wingetArgs = @('install', '--id', $Id, '-e', '--source', 'winget',
        '--accept-package-agreements', '--accept-source-agreements') + $Extra
    & winget @wingetArgs
    if ($LASTEXITCODE -ne 0) { Write-Note "winget skončil s kódom $LASTEXITCODE – overím, či je $Id nainštalovaný." }
}

# ---------------------------------------------------------------- hľadanie nástrojov

function Find-Git {
    $cmd = Get-Command git -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Git\cmd\git.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Git\cmd\git.exe')
    )
    foreach ($p in $candidates) { if (Test-Path $p) { return $p } }
    return $null
}

function Find-Flutter {
    $local = Join-Path $ToolsDir 'flutter\bin\flutter.bat'
    if (Test-Path $local) { return $local }
    $cmd = Get-Command flutter -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Test-VisualStudio {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) { return $false }
    $found = & $vswhere -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    return [bool]$found
}

function Find-AndroidSdk {
    $candidates = @(
        $env:ANDROID_HOME,
        $env:ANDROID_SDK_ROOT,
        (Join-Path $env:LOCALAPPDATA 'Android\Sdk'),
        (Join-Path $ToolsDir 'android-sdk')
    )
    foreach ($c in $candidates) {
        if ((Test-SafePath $c) -and (Test-Path (Join-Path $c 'cmdline-tools\latest\bin\sdkmanager.bat'))) {
            return $c
        }
    }
    return $null
}

# ---------------------------------------------------------------- inštalácia

function Install-Flutter([string]$TempDir) {
    $releases = Invoke-RestMethod -Uri $FlutterReleasesUrl -UseBasicParsing
    $stableHash = $releases.current_release.stable
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
    $candidates = @($releases.releases | Where-Object { $_.hash -eq $stableHash -and $_.channel -eq 'stable' })
    $release = $candidates | Where-Object { $_.dart_sdk_arch -eq $arch } | Select-Object -First 1
    if (-not $release) { $release = $candidates | Select-Object -First 1 }
    if (-not $release) { throw 'Nenašiel som aktuálnu stabilnú verziu Fluttera.' }

    Write-Host "    verzia $($release.version)"
    $zip = Join-Path $TempDir 'flutter.zip'
    Get-File "$($releases.base_url)/$($release.archive)" $zip

    if ($release.sha256) {
        $hash = (Get-FileHash -Path $zip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($hash -ne $release.sha256.ToLowerInvariant()) {
            throw 'Kontrolný súčet Fluttera nesedí – súbor sa stiahol poškodený. Spusti skript znova.'
        }
        Write-Host '    kontrolný súčet SHA-256 sedí'
    }

    Write-Host '    rozbaľujem (pár minút)...'
    Expand-Zip $zip $ToolsDir
    Remove-Item $zip -Force
    $bat = Join-Path $ToolsDir 'flutter\bin\flutter.bat'
    if (-not (Test-Path $bat)) { throw 'Flutter sa nerozbalil správne.' }
    return $bat
}

function Assert-FlutterVersion([string]$Flutter) {
    Write-Host '    zisťujem verziu (prvé spustenie Fluttera trvá aj pár minút)...'
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $text = (& $Flutter --version --machine) -join "`n"
    $ErrorActionPreference = $previous

    $m = [regex]::Match($text, '"frameworkVersion"\s*:\s*"(\d+)\.(\d+)\.(\d+)')
    if (-not $m.Success) {
        Write-Note 'Verziu Fluttera sa nepodarilo zistiť, pokračujem.'
        return
    }
    $version = [version]('{0}.{1}.{2}' -f $m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value)
    Write-Ok "Flutter $version"
    if ($version -lt [version]'3.24.0') {
        if (Read-YesNo "Projekt potrebuje Flutter 3.24 alebo novší. Spustiť 'flutter upgrade'?") {
            Invoke-Native $Flutter @('upgrade')
        }
        else {
            throw 'Flutter je príliš starý.'
        }
    }
}

function Install-Jdk([string]$TempDir) {
    $jdk = Join-Path $ToolsDir 'jdk17'
    if (Test-Path (Join-Path $jdk 'bin\java.exe')) { return $jdk }
    $zip = Join-Path $TempDir 'jdk17.zip'
    Get-File $JdkUrl $zip
    $out = Join-Path $TempDir 'jdk'
    if (Test-Path $out) { Remove-Item $out -Recurse -Force }
    Expand-Zip $zip $out
    $inner = Get-ChildItem -Path $out -Directory | Select-Object -First 1
    if (-not $inner) { throw 'JDK sa nerozbalil správne.' }
    Move-Item -Path $inner.FullName -Destination $jdk
    Remove-Item $zip -Force
    return $jdk
}

function Install-AndroidCmdlineTools([string]$TempDir) {
    $sdk = Join-Path $ToolsDir 'android-sdk'

    # Číslo najnovšej verzie zistíme z oficiálneho zoznamu balíkov.
    $build = $null
    foreach ($url in $AndroidRepoUrls) {
        try {
            $xml = (Invoke-WebRequest -Uri $url -UseBasicParsing).Content
            $builds = @([regex]::Matches($xml, 'commandlinetools-win-(\d+)_latest\.zip') |
                    ForEach-Object { [long]$_.Groups[1].Value })
            if ($builds.Count -gt 0) {
                $build = [long]($builds | Measure-Object -Maximum).Maximum
                break
            }
        }
        catch { }
    }
    if (-not $build) { $build = $CmdlineToolsFallbackBuild }

    $zip = Join-Path $TempDir 'cmdline-tools.zip'
    Get-File "https://dl.google.com/android/repository/commandlinetools-win-$($build)_latest.zip" $zip
    $out = Join-Path $TempDir 'cmdline'
    if (Test-Path $out) { Remove-Item $out -Recurse -Force }
    Expand-Zip $zip $out

    $dest = Join-Path $sdk 'cmdline-tools\latest'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    Move-Item -Path (Join-Path $out 'cmdline-tools') -Destination $dest
    Remove-Item $zip -Force
    return $sdk
}

function Find-Iscc {
    $cmd = Get-Command iscc -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, (Join-Path $env:LOCALAPPDATA 'Programs'))
    foreach ($root in $roots) {
        if (-not $root) { continue }
        foreach ($name in @('Inno Setup 7', 'Inno Setup 6')) {
            $candidate = Join-Path $root "$name\ISCC.exe"
            if (Test-Path $candidate) { return $candidate }
        }
    }
    $uninstallKeys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    foreach ($key in $uninstallKeys) {
        $entries = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like 'Inno Setup*' -and $_.InstallLocation }
        foreach ($entry in $entries) {
            $candidate = Join-Path $entry.InstallLocation 'ISCC.exe'
            if (Test-Path $candidate) { return $candidate }
        }
    }
    return $null
}

function Get-AppVersion([string]$ProjectDir) {
    $match = Select-String -Path (Join-Path $ProjectDir 'pubspec.yaml') -Pattern '^version:\s*([0-9.]+)' |
        Select-Object -First 1
    if ($match) { return $match.Matches[0].Groups[1].Value }
    return '1.0.0'
}

# ---------------------------------------------------------------- hlavný postup

function Main {
    $projectSource = Split-Path -Parent $PSScriptRoot

    Write-Host ''
    Write-Host 'Chameo – inštalácia nástrojov a zostavenie' -ForegroundColor White
    Write-Host '========================================='

    if (-not (Test-SafePath $ToolsDir)) {
        throw "Cesta pre nástroje '$ToolsDir' musí byť bez medzier a diakritiky. Spusti napr.: Nainstaluj_a_zostav.bat -ToolsDir D:\dev"
    }

    Write-Host ''
    Write-Host 'Čo chceš zostaviť?'
    Write-Host '  1 - Windows (inštalátor .exe)'
    Write-Host '  2 - Android (.apk)'
    Write-Host '  3 - oboje'
    $choice = ''
    while ($choice -notin @('1', '2', '3')) {
        $choice = (Read-Host 'Voľba [3]').Trim()
        if ($choice -eq '') { $choice = '3' }
    }
    $wantWindows = $choice -in @('1', '3')
    $wantAndroid = $choice -in @('2', '3')

    # --- plán
    $git = Find-Git
    $flutterBat = Find-Flutter
    $haveVs = Test-VisualStudio
    $plan = @()
    if (-not $git) { $plan += 'Git (cez winget, Windows si vypýta povolenie správcu)' }
    if (-not $flutterBat) { $plan += "Flutter SDK do $ToolsDir\flutter (cca 1 GB sťahovania)" }
    if ($wantWindows -and -not $haveVs) {
        $plan += 'Visual Studio 2022 Build Tools s C++ (cez winget, niekoľko GB, povolenie správcu)'
    }
    if ($wantWindows -and -not (Find-Iscc)) {
        $plan += 'Inno Setup (cez winget) – z neho sa vyrobí inštalátor Chameo'
    }
    if ($wantAndroid) {
        if (-not (Test-Path (Join-Path $ToolsDir 'jdk17\bin\java.exe'))) { $plan += "JDK 17 (Eclipse Temurin) do $ToolsDir\jdk17" }
        if (-not (Find-AndroidSdk)) { $plan += "Android SDK do $ToolsDir\android-sdk" }
        $plan += 'pri prvom Android builde si Gradle stiahne ďalšie súčasti (aj NDK, spolu niekoľko GB)'
    }

    Write-Host ''
    if ($plan.Count -gt 0) {
        Write-Host 'Stiahnem a nainštalujem:'
        foreach ($item in $plan) { Write-Host "  - $item" }
    }
    else {
        Write-Host 'Všetky nástroje už máš.'
    }
    Write-Host 'Potom nastavím ikony a názov, spustím testy a zostavím appku.'
    Write-Host 'Celé to môže trvať aj desiatky minút. Pokračovaním súhlasíš s licenciami'
    Write-Host 'inštalovaných nástrojov (licencie Androidu potvrdíš zvlášť).'
    $drive = (Split-Path -Qualifier $ToolsDir).TrimEnd(':')
    $psDrive = Get-PSDrive -Name $drive -ErrorAction SilentlyContinue
    if ($psDrive) {
        $freeGb = [math]::Floor($psDrive.Free / 1073741824)
        if ($freeGb -lt 15) { Write-Note "Na disku $($drive): je voľných len $freeGb GB, odporúčam aspoň 15 GB." }
    }
    Write-Host ''
    if (-not (Read-YesNo 'Pokračovať?')) {
        Write-Host 'Zrušené.'
        return
    }

    try {
        New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
    }
    catch {
        throw "Nemôžem vytvoriť $ToolsDir. Spusti napr.: Nainstaluj_a_zostav.bat -ToolsDir D:\dev"
    }
    $temp = Join-Path $ToolsDir '_stiahnute'
    New-Item -ItemType Directory -Force -Path $temp | Out-Null

    # --- cache mimo profilu s diakritikou/medzerou
    if (-not (Test-SafePath $env:USERPROFILE)) {
        Write-Step "Cesta k tvojmu profilu má medzeru alebo diakritiku – cache dám do $ToolsDir"
        $redirects = @(
            @('PUB_CACHE', 'pub-cache'),
            @('GRADLE_USER_HOME', 'gradle'),
            @('ANDROID_USER_HOME', 'android-user')
        )
        foreach ($pair in $redirects) {
            $name = $pair[0]
            $current = [Environment]::GetEnvironmentVariable($name, 'User')
            if (-not $current) {
                Set-UserEnv $name (Join-Path $ToolsDir $pair[1])
                Write-Ok "$name = $(Join-Path $ToolsDir $pair[1])"
            }
        }
    }

    # --- Git
    Write-Step 'Git'
    if (-not $git) {
        Install-WithWinget 'Git.Git'
        Update-SessionPath
        $git = Find-Git
        if (-not $git) { throw 'Git sa nepodarilo nájsť ani po inštalácii. Reštartuj počítač a spusti skript znova.' }
    }
    $gitDir = Split-Path -Parent $git
    if (@($env:Path.Split(';')) -notcontains $gitDir) { $env:Path = "$gitDir;$env:Path" }
    Write-Ok $git

    # --- Flutter
    Write-Step 'Flutter SDK'
    if (-not $flutterBat) { $flutterBat = Install-Flutter $temp }
    Add-UserPath (Split-Path -Parent $flutterBat)
    Write-Ok $flutterBat
    Assert-FlutterVersion $flutterBat

    # --- Windows
    if ($wantWindows) {
        Write-Step 'Visual Studio Build Tools (C++)'
        if ($haveVs) {
            Write-Ok 'už nainštalované'
        }
        else {
            Write-Note 'Inštalácia beží vo vlastnom okne a môže trvať 15-30 minút.'
            Install-WithWinget 'Microsoft.VisualStudio.2022.BuildTools' @(
                '--override',
                '--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.VC.CMake.Project --includeRecommended'
            )
            if (Test-VisualStudio) { Write-Ok 'nainštalované' }
            else { Write-Note 'Visual Studio sa nenašlo – flutter doctor na konci ukáže, čo chýba.' }
        }
    }

    # --- Android
    if ($wantAndroid) {
        Write-Step 'JDK 17'
        $jdk = Install-Jdk $temp
        $env:JAVA_HOME = $jdk
        Write-Ok $jdk

        Write-Step 'Android SDK'
        $sdk = Find-AndroidSdk
        if (-not $sdk) { $sdk = Install-AndroidCmdlineTools $temp }
        if (-not $env:ANDROID_HOME) { Set-UserEnv 'ANDROID_HOME' $sdk }
        $env:ANDROID_HOME = $sdk
        Write-Ok $sdk
        Invoke-Native $flutterBat @('config', "--android-sdk=$sdk", "--jdk-dir=$jdk")

        Write-Step 'Licencie Android SDK – prečítaj si ich a potvrď (y + Enter)'
        Invoke-Native $flutterBat @('doctor', '--android-licenses') -AllowFail

        Write-Step 'Balíky Android SDK'
        $pkgFile = Join-Path $temp 'android-packages.txt'
        Set-Content -Path $pkgFile -Value $AndroidPackages -Encoding ASCII
        $sdkmanager = Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
        Invoke-Native $sdkmanager @("--sdk_root=$sdk", "--package_file=$pkgFile")
    }

    # --- projekt
    Write-Step 'Projekt'
    $projectDir = $projectSource
    if (-not (Test-SafePath $projectSource)) {
        $projectDir = Join-Path $ToolsDir $ProjectName
        Write-Note 'Cesta k projektu má medzeru alebo diakritiku, s tým build na Windows padá.'
        Write-Note "Kopírujem projekt do $projectDir – ďalej pracuj tam."
        & robocopy $projectSource $projectDir /E /XD build .dart_tool /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw 'Kopírovanie projektu zlyhalo.' }
    }
    Write-Ok $projectDir

    Push-Location $projectDir
    try {
        Invoke-Native $flutterBat @('create', '--project-name', $ProjectName, '--org', 'com.example', "--platforms=$Platforms", '.')
        Invoke-Native $flutterBat @('pub', 'get')

        Write-Step 'Ikony a názov aplikácie'
        $dartBat = Join-Path (Split-Path -Parent $flutterBat) 'dart.bat'
        Invoke-Native $dartBat @('run', 'flutter_launcher_icons') -AllowFail
        if ($script:NativeExit -ne 0) { Write-Note 'Ikony sa nepodarilo vygenerovať – appka bude mať predvolenú ikonu.' }
        Invoke-Native $dartBat @('run', 'tools/apply_branding.dart') -AllowFail
        if ($script:NativeExit -ne 0) { Write-Note 'Názov sa nepodarilo nastaviť – appka sa bude volať chameo.' }
        $version = Get-AppVersion $projectDir

        Write-Step 'Testy (Argon2id so 64 MiB, v testoch to chvíľu trvá)'
        Invoke-Native $flutterBat @('test') -AllowFail
        $testsOk = ($script:NativeExit -eq 0)
        if ($testsOk) { Write-Ok 'všetky testy prešli' }
        else { Write-Note 'Niektoré testy zlyhali – výpis vyššie. Pokračujem v zostavení.' }

        $outDir = Join-Path $projectDir 'vystup'
        New-Item -ItemType Directory -Force -Path $outDir | Out-Null

        if ($wantWindows) {
            Write-Step 'Zostavenie pre Windows'
            Invoke-Native $flutterBat @('build', 'windows', '--release')
            $release = Get-ChildItem -Path 'build\windows' -Directory -Recurse -Filter 'Release' |
                Where-Object { $_.FullName -like '*\runner\Release' } | Select-Object -First 1
            if (-not $release) { throw 'Nenašiel som výsledok buildu pre Windows.' }
            $dest = Join-Path $outDir 'windows'
            if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
            Copy-Item -Path $release.FullName -Destination $dest -Recurse
            Write-Ok "$dest\$ProjectName.exe (prenosná verzia, bez inštalácie)"

            Write-Step 'Inštalátor pre Windows'
            $iscc = Find-Iscc
            if (-not $iscc) {
                Install-WithWinget 'JRSoftware.InnoSetup.7'
                $iscc = Find-Iscc
            }
            if (-not $iscc) {
                Install-WithWinget 'JRSoftware.InnoSetup'
                $iscc = Find-Iscc
            }
            if (-not $iscc) {
                Write-Note 'Inno Setup sa nenašiel – inštalátor preskakujem, appka je v priečinku vystup\windows.'
            }
            else {
                Invoke-Native $iscc @('/Qp', "/DAppVersion=$version", "/DBuildDir=$($release.FullName)", "/O$outDir", 'installer\chameo.iss') -AllowFail
                $setupExe = Join-Path $outDir "$AppName-Setup-$version.exe"
                if ($script:NativeExit -eq 0 -and (Test-Path $setupExe)) {
                    Write-Ok $setupExe
                    Write-Note 'Inštaluje sa len pre teba (bez práv správcu) – pridá Chameo do Štartu a dá sa odinštalovať.'
                    if (Read-YesNo 'Spustiť inštalátor teraz?') { Start-Process -FilePath $setupExe }
                }
                else {
                    Write-Note 'Inštalátor sa nepodarilo vytvoriť (výpis vyššie). Appka je aj tak v priečinku vystup\windows.'
                }
            }
        }

        if ($wantAndroid) {
            Write-Step 'Zostavenie pre Android (prvý build sťahuje Gradle a NDK, môže trvať dlho)'
            Invoke-Native $flutterBat @('build', 'apk', '--release')
            $apk = 'build\app\outputs\flutter-apk\app-release.apk'
            if (-not (Test-Path $apk)) { throw 'Nenašiel som výsledné APK.' }
            $apkOut = Join-Path $outDir "$AppName-$version.apk"
            Copy-Item -Path $apk -Destination $apkOut -Force
            Write-Ok $apkOut

            $adb = Join-Path $sdk 'platform-tools\adb.exe'
            $connected = @()
            if (Test-Path $adb) {
                Invoke-Native $adb @('start-server') -AllowFail
                $previous = $ErrorActionPreference
                $ErrorActionPreference = 'Continue'
                $connected = @(& $adb devices | Select-String -Pattern '^\S+\s+device$')
                $ErrorActionPreference = $previous
            }
            if ($connected.Count -gt 0 -and (Read-YesNo 'Je pripojený mobil. Nainštalovať doň Chameo cez USB?')) {
                Invoke-Native $adb @('install', '-r', $apkOut) -AllowFail
                if ($script:NativeExit -eq 0) { Write-Ok 'Chameo je v mobile.' }
                else { Write-Note 'Inštalácia zlyhala. Ak je v mobile staršia verzia z iného počítača, odinštaluj ju a skús znova.' }
            }
            else {
                Write-Note 'APK skopíruj do mobilu a otvor ho (povoľ inštaláciu z tohto zdroja).'
                Write-Note 'Alebo zapni v mobile ladenie cez USB, pripoj ho a spusti skript znova – nainštalujem ho sám.'
            }
        }
    }
    finally {
        Pop-Location
    }

    Write-Step 'Kontrola prostredia (flutter doctor)'
    Invoke-Native $flutterBat @('doctor') -AllowFail
    Write-Note 'Upozornenia na Android Studio, Chrome či VS Code ignoruj – na build ich netreba.'

    Remove-Item -Path $temp -Recurse -Force -ErrorAction SilentlyContinue

    Write-Host ''
    Write-Host 'Hotovo.' -ForegroundColor Green
    Write-Host "Výsledok: $outDir"
    Write-Host 'Nový build neskôr: spusti tento skript znova – hotové kroky preskočí.'
    Start-Process explorer.exe $outDir
}

try {
    Main
}
catch {
    Write-Host ''
    Write-Host "CHYBA: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Výpis vyššie ukazuje, kde to zlyhalo. Skript môžeš spustiť znova – hotové kroky preskočí.' -ForegroundColor Red
    exit 1
}
