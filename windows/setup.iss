#ifndef AppVersion
  #define AppVersion "1.5.0"
#endif
#ifndef StageDir
  #define StageDir "..\dist\Deadlines"
#endif
#ifndef OutputDir
  #define OutputDir "..\dist"
#endif

[Setup]
AppId={{9565BF9D-B112-4B3A-8662-4118E3B91329}
AppName=Deadlines
AppVersion={#AppVersion}
AppPublisher=George Karagiannidis
AppPublisherURL=https://github.com/Geokaragiann/plasma-deadlines
AppSupportURL=https://github.com/Geokaragiann/plasma-deadlines/issues
DefaultDirName={localappdata}\Programs\Deadlines
DefaultGroupName=Deadlines
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#OutputDir}
OutputBaseFilename=Deadlines-{#AppVersion}-Windows-x64-Setup
SetupIconFile=app.ico
UninstallDisplayIcon={app}\Deadlines.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts"; Flags: unchecked

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Deadlines"; Filename: "{app}\Deadlines.exe"; AppUserModelID: "org.yorikas.deadlines"
Name: "{autodesktop}\Deadlines"; Filename: "{app}\Deadlines.exe"; AppUserModelID: "org.yorikas.deadlines"; Tasks: desktopicon

[Run]
Filename: "{app}\Deadlines.exe"; Description: "Launch Deadlines"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  StartupCommand: String;
  RunKey: String;
begin
  if CurUninstallStep = usUninstall then begin
    RunKey := 'Software\Microsoft\Windows\CurrentVersion\Run';
    if RegQueryStringValue(HKCU, RunKey, 'org.yorikas.deadlines', StartupCommand) then
      if CompareText(StartupCommand, '"' + ExpandConstant('{app}\Deadlines.exe') + '" --background') = 0 then
        RegDeleteValue(HKCU, RunKey, 'org.yorikas.deadlines');
  end;
end;
