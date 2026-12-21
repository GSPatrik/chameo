; Chameo - instalator pre Windows (Inno Setup 6.3+ alebo 7).
; Spusta ho tools\setup_windows.ps1, rucne napr.:
;   ISCC.exe /DAppVersion=1.1.0 /DBuildDir=C:\...\build\windows\x64\runner\Release /OC:\...\vystup installer\chameo.iss
;
; Instaluje sa len pre aktualneho pouzivatela (bez prav spravcu) do
; %LOCALAPPDATA%\Programs\Chameo, s polozkou v Starte a odinstalovanim.

#ifndef AppVersion
  #define AppVersion "1.3.0"
#endif
#ifndef BuildDir
  #define BuildDir "..\build\windows\x64\runner\Release"
#endif
#define AppName "Chameo"
#define AppExe "chameo.exe"

[Setup]
AppId={{E5C6CD65-4046-451E-A1A6-E7AEFA61D0BE}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppName}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputBaseFilename=Chameo-Setup-{#AppVersion}
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=auto
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes

[Languages]
#if FileExists(AddBackslash(CompilerPath) + "Languages\Slovak.isl")
Name: "sk"; MessagesFile: "compiler:Languages\Slovak.isl"
#endif
#if FileExists(AddBackslash(CompilerPath) + "Languages\Czech.isl")
Name: "cs"; MessagesFile: "compiler:Languages\Czech.isl"
#endif
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[UninstallDelete]
; Jediny subor, ktory appka zapisuje (zvoleny vzhlad).
Type: filesandordirs; Name: "{userappdata}\Chameo"

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
; Po tichej aktualizacii z aplikacie (updater) sa Chameo znova spusti.
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: WizardSilent
