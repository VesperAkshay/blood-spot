; Blood Spotlight — Inno Setup 6 Installer Script
; Produces BloodSpotlight-Setup-<tag>-win-x64.exe
;
; Build from repo root:
;   ISCC.exe /DMyAppTag=v0.2.0 /DMyAppVersion=0.2.0 packaging\installer.iss
;
; Privileges & Security Model:
;   - Setup requires Administrator so it can install to C:\Program Files\BloodSpotlight,
;     lock down explicit-only ACLs on Program Files and C:\ProgramData\BloodSpotlight,
;     and register BloodSpotlight-Indexer (RunLevel=Highest, Priority=4).
;   - The floating search UI (spotlight.exe) is registered strictly as RunLevel=Limited
;     (Priority=4, Delay=1s, --start-hidden) and NEVER runs elevated.

#ifndef MyAppTag
  #define MyAppTag "v0.2.0"
#endif
#ifndef MyAppVersion
  #define MyAppVersion "0.2.0"
#endif

[Setup]
AppId={{B7D0C5A2-6F91-4E5B-9A4C-2B8F0D1E7C31}
AppName=Blood Spotlight
AppVersion={#MyAppVersion}
AppVerName=Blood Spotlight {#MyAppTag}
AppPublisher=VesperAkshay
AppPublisherURL=https://github.com/VesperAkshay/blood-spot
AppSupportURL=https://github.com/VesperAkshay/blood-spot/issues
AppUpdatesURL=https://github.com/VesperAkshay/blood-spot/releases
DefaultDirName={autopf}\BloodSpotlight
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..
OutputBaseFilename=BloodSpotlight-Setup-{#MyAppTag}-win-x64
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
LicenseFile=..\LICENSE
UninstallDisplayName=Blood Spotlight
UninstallDisplayIcon={app}\spotlight.exe
VersionInfoVersion={#MyAppVersion}.0
VersionInfoProductTextVersion={#MyAppTag}
CloseApplications=no
RestartApplications=no
ChangesEnvironment=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "autostart"; Description: "Launch automatically at logon (current user only)"; GroupDescription: "Startup options:"
Name: "theme_iron"; Description: "Iron dark (default)"; GroupDescription: "Default search bar theme:"; Flags: exclusive
Name: "theme_paper"; Description: "Paper light"; GroupDescription: "Default search bar theme:"; Flags: exclusive unchecked

[Dirs]
Name: "{commonappdata}\BloodSpotlight"

[Files]
Source: "..\dist\indexer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\spotlight.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\pipe_cli.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\install.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\uninstall.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\CHANGELOG.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Blood Spotlight"; Filename: "{app}\spotlight.exe"; WorkingDir: "{app}"

[Run]
; Lock down Program Files install directory (Users: Read & Execute only; Admins/SYSTEM: Full)
Filename: "{sys}\icacls.exe"; Parameters: """{app}"" /inheritance:d"; Flags: runhidden; StatusMsg: "Securing install directory permissions..."
Filename: "{sys}\icacls.exe"; Parameters: """{app}"" /grant:r ""NT AUTHORITY\SYSTEM:(OI)(CI)F"" ""BUILTIN\Administrators:(OI)(CI)F"" ""BUILTIN\Users:(OI)(CI)RX"""; Flags: runhidden; StatusMsg: "Securing install directory permissions..."

; Lock down ProgramData cache directory (explicit-only ACLs: remove inherited Users/CREATOR OWNER write access)
Filename: "{sys}\icacls.exe"; Parameters: """{commonappdata}\BloodSpotlight"" /inheritance:r"; Flags: runhidden; StatusMsg: "Securing index cache directory permissions..."
Filename: "{sys}\icacls.exe"; Parameters: """{commonappdata}\BloodSpotlight"" /remove:g ""CREATOR OWNER"" ""BUILTIN\Users"""; Flags: runhidden; StatusMsg: "Securing index cache directory permissions..."
Filename: "{sys}\icacls.exe"; Parameters: """{commonappdata}\BloodSpotlight"" /grant:r ""NT AUTHORITY\SYSTEM:(OI)(CI)F"" ""BUILTIN\Administrators:(OI)(CI)F"" ""BUILTIN\Users:(OI)(CI)RX"""; Flags: runhidden; StatusMsg: "Securing index cache directory permissions..."

; Optionally start both scheduled tasks immediately after interactive setup finishes
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -NonInteractive -WindowStyle Hidden -Command ""Start-ScheduledTask -TaskName 'BloodSpotlight-Indexer'; Start-Sleep -Seconds 2; Start-ScheduledTask -TaskName 'BloodSpotlight-UI'"""; Description: "Start Blood Spotlight now"; Tasks: autostart; Flags: postinstall nowait skipifsilent runhidden

[UninstallRun]
Filename: "{sys}\schtasks.exe"; Parameters: "/End /TN ""BloodSpotlight-UI"""; Flags: runhidden; RunOnceId: "EndUITask"
Filename: "{sys}\schtasks.exe"; Parameters: "/End /TN ""BloodSpotlight-Indexer"""; Flags: runhidden; RunOnceId: "EndIndexerTask"
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""BloodSpotlight-UI"" /F"; Flags: runhidden; RunOnceId: "DeleteUITask"
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""BloodSpotlight-Indexer"" /F"; Flags: runhidden; RunOnceId: "DeleteIndexerTask"
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -NonInteractive -WindowStyle Hidden -Command ""Get-Process -Name spotlight,indexer -ErrorAction SilentlyContinue | Where-Object {{ $_.Path -and $_.Path -like '{app}\*' }} | Stop-Process -Force -ErrorAction SilentlyContinue"""; Flags: runhidden; RunOnceId: "StopProcesses"

[Code]
var
  TrustPage: TOutputMsgMemoWizardPage;

procedure InitializeWizard;
var
  TrustText: AnsiString;
begin
  TrustText :=
    'WHY THE INDEXER NEEDS ADMINISTRATOR' + #13#10 +
    'Blood Spotlight reads the NTFS Master File Table (MFT) and live USN Change' + #13#10 +
    'Journal directly using Windows read-only volume handles (GENERIC_READ).' + #13#10 +
    'Windows requires Administrator privileges to open raw NTFS volumes. The' + #13#10 +
    'indexer NEVER modifies, moves, executes, or deletes any file on your drive.' + #13#10 + #13#10 +
    'THE SEARCH UI NEVER RUNS ELEVATED' + #13#10 +
    'The floating search bar (spotlight.exe) runs strictly as a standard,' + #13#10 +
    'non-elevated user (RunLevel=Limited). It talks to indexer.exe over a' + #13#10 +
    'protected named pipe restricted to your user SID that accepts only bounded,' + #13#10 +
    'read-only queries. Opening or revealing files always runs non-elevated.' + #13#10 + #13#10 +
    'UNSIGNED BINARIES (SMARTSCREEN WARNING)' + #13#10 +
    'Current releases are unsigned, so Windows SmartScreen may show a' + #13#10 +
    '"Windows protected your PC" prompt on first launch. Verify your download' + #13#10 +
    'against SHA256SUMS.txt attached to the GitHub Release:' + #13#10 +
    'https://github.com/VesperAkshay/blood-spot/releases' + #13#10 + #13#10 +
    'DRIVE SUPPORT & ACCOUNT SCOPE' + #13#10 +
    'Supports local NTFS drives only (C: by default; no ReFS/FAT/exFAT or' + #13#10 +
    'network shares). Per-user logon tasks and configuration are created for' + #13#10 +
    'the currently elevating account only.';

  TrustPage := CreateOutputMsgMemoPage(
    wpWelcome,
    'Before You Install',
    'Permissions, security model, and unsigned binary notice.',
    'Please review how Blood Spotlight handles privileges on your PC:',
    TrustText
  );
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
  InstallDirEsc: String;
begin
  InstallDirEsc := ExpandConstant('{app}');
  StringChangeEx(InstallDirEsc, '''', '''''', True);

  Exec(ExpandConstant('{sys}\schtasks.exe'), '/End /TN "BloodSpotlight-UI"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec(ExpandConstant('{sys}\schtasks.exe'), '/End /TN "BloodSpotlight-Indexer"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec(
    ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
    '-NoProfile -NonInteractive -WindowStyle Hidden -Command "Get-Process -Name spotlight,indexer -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like ''' + InstallDirEsc + '\*'' } | Stop-Process -Force -ErrorAction SilentlyContinue"',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ResultCode
  );
  Sleep(300);
  Result := '';
end;

procedure UpdateConfigTheme;
var
  CfgDir: String;
  CfgPath: String;
  ThemeVal: String;
  Lines: TArrayOfString;
  I: Integer;
  Found: Boolean;
  Trimmed: String;
begin
  if WizardIsTaskSelected('theme_paper') then
    ThemeVal := 'paper'
  else
    ThemeVal := 'iron';

  CfgDir := ExpandConstant('{userappdata}\BloodSpotlight');
  ForceDirectories(CfgDir);
  CfgPath := CfgDir + '\config.txt';

  if FileExists(CfgPath) and LoadStringsFromFile(CfgPath, Lines) then
  begin
    Found := False;
    for I := 0 to GetArrayLength(Lines) - 1 do
    begin
      Trimmed := Trim(Lines[I]);
      if Lowercase(Copy(Trimmed, 1, 6)) = 'theme=' then
      begin
        Lines[I] := 'theme=' + ThemeVal;
        Found := True;
      end;
    end;
    if not Found then
    begin
      SetArrayLength(Lines, GetArrayLength(Lines) + 1);
      Lines[GetArrayLength(Lines) - 1] := 'theme=' + ThemeVal;
    end;
    SaveStringsToUTF8FileWithoutBOM(CfgPath, Lines, False);
  end
  else
  begin
    SetArrayLength(Lines, 8);
    Lines[0] := '# Blood Spotlight configuration';
    Lines[1] := '# Hotkey fallback order if busy: Alt+Space -> Win+Alt+Space -> Ctrl+Shift+Space -> Ctrl+Alt+K';
    Lines[2] := '# hotkey=Alt+Space';
    Lines[3] := '';
    Lines[4] := '# Theme: iron (dark default) or paper (light)';
    Lines[5] := 'theme=' + ThemeVal;
    Lines[6] := '';
    Lines[7] := 'show_other_users=false';
    SaveStringsToUTF8FileWithoutBOM(CfgPath, Lines, False);
  end;
end;

procedure RegisterAutostartTasks;
var
  ScriptPath: String;
  ScriptLines: TArrayOfString;
  InstallDirEsc: String;
  ResultCode: Integer;
begin
  InstallDirEsc := ExpandConstant('{app}');
  StringChangeEx(InstallDirEsc, '''', '''''', True);

  ScriptPath := ExpandConstant('{tmp}\register-blood-spotlight-tasks.ps1');
  SetArrayLength(ScriptLines, 24);
  ScriptLines[0] := '$ErrorActionPreference = "Stop"';
  ScriptLines[1] := '$installDir = ''' + InstallDirEsc + '''';
  ScriptLines[2] := '$userId = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name';
  ScriptLines[3] := '$userName = $userId.Split("\")[-1]';
  ScriptLines[4] := '$indexerExe = Join-Path $installDir "indexer.exe"';
  ScriptLines[5] := '$uiExe = Join-Path $installDir "spotlight.exe"';
  ScriptLines[6] := '$psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"';
  ScriptLines[7] := '$idxExeEsc = $indexerExe.Replace("''", "''''"); $uiExeEsc = $uiExe.Replace("''", "''''"); $userEsc = $userName.Replace("''", "''''")';
  ScriptLines[8] := '$idxArgs = "-NoProfile -NonInteractive -WindowStyle Hidden -Command `"Start-Process -FilePath ''$idxExeEsc'' -ArgumentList ''C'',''--user'',''$userEsc'' -WindowStyle Hidden`""';
  ScriptLines[9] := '$uiArgs = "-NoProfile -NonInteractive -WindowStyle Hidden -Command `"Start-Process -FilePath ''$uiExeEsc'' -ArgumentList ''--start-hidden'' -WindowStyle Hidden`""';
  ScriptLines[10] := '$idxSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -Priority 4 -ExecutionTimeLimit ([TimeSpan]::Zero) -Hidden';
  ScriptLines[11] := '$uiSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -Priority 4 -ExecutionTimeLimit ([TimeSpan]::Zero) -Hidden';
  ScriptLines[12] := '$idxAction = New-ScheduledTaskAction -Execute $psExe -Argument $idxArgs -WorkingDirectory $installDir';
  ScriptLines[13] := '$idxTrigger = New-ScheduledTaskTrigger -AtLogOn -User $userId';
  ScriptLines[14] := '$idxTrigger.Delay = "PT0S"';
  ScriptLines[15] := '$idxPrincipal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Highest';
  ScriptLines[16] := 'Unregister-ScheduledTask -TaskName "BloodSpotlight-Indexer" -Confirm:$false -ErrorAction SilentlyContinue';
  ScriptLines[17] := 'Register-ScheduledTask -TaskName "BloodSpotlight-Indexer" -Action $idxAction -Trigger $idxTrigger -Principal $idxPrincipal -Settings $idxSettings -Description "Blood Spotlight elevated read-only NTFS indexer (runs for $userId only)." | Out-Null';
  ScriptLines[18] := '$uiAction = New-ScheduledTaskAction -Execute $psExe -Argument $uiArgs -WorkingDirectory $installDir';
  ScriptLines[19] := '$uiTrigger = New-ScheduledTaskTrigger -AtLogOn -User $userId';
  ScriptLines[20] := '$uiTrigger.Delay = "PT1S"';
  ScriptLines[21] := '$uiPrincipal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited';
  ScriptLines[22] := 'Unregister-ScheduledTask -TaskName "BloodSpotlight-UI" -Confirm:$false -ErrorAction SilentlyContinue';
  ScriptLines[23] := 'Register-ScheduledTask -TaskName "BloodSpotlight-UI" -Action $uiAction -Trigger $uiTrigger -Principal $uiPrincipal -Settings $uiSettings -Description "Blood Spotlight non-elevated floating search UI (runs for $userId only)." | Out-Null';

  if SaveStringsToUTF8FileWithoutBOM(ScriptPath, ScriptLines, False) then
  begin
    Exec(
      ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + ScriptPath + '"',
      '',
      SW_HIDE,
      ewWaitUntilTerminated,
      ResultCode
    );
    DeleteFile(ScriptPath);
    if (ResultCode <> 0) and (not WizardSilent) then
      MsgBox('Warning: Could not register logon scheduled tasks (exit code ' + IntToStr(ResultCode) + '). You can run install.ps1 from an elevated PowerShell prompt to configure auto-start.', mbInformation, MB_OK);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    UpdateConfigTheme;
    if WizardIsTaskSelected('autostart') then
      RegisterAutostartTasks;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  CfgDir: String;
  CacheDir: String;
begin
  if (CurUninstallStep = usPostUninstall) and (not UninstallSilent) then
  begin
    CfgDir := ExpandConstant('{userappdata}\BloodSpotlight');
    if DirExists(CfgDir) then
    begin
      if MsgBox('Remove your configuration and launch history in ' + CfgDir + '?', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
        DelTree(CfgDir, True, True, True);
    end;

    CacheDir := ExpandConstant('{commonappdata}\BloodSpotlight');
    if FileExists(CacheDir + '\index.bin') or FileExists(CacheDir + '\recent.bin') then
    begin
      if MsgBox('Remove cached index data in ' + CacheDir + '?', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      begin
        DeleteFile(CacheDir + '\index.bin');
        DeleteFile(CacheDir + '\recent.bin');
        RemoveDir(CacheDir);
      end;
    end;
  end;
end;
