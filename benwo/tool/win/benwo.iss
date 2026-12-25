; 本我 Windows 安装包（Inno Setup）。装在你自己的用户文件夹里，不需要管理员。
#define App "本我"
[Setup]
AppId={{7C1E5E1C-2B8F-4C8E-9C63-6B656E776F01}
AppName={#App}
AppVersion={#BenwoVer}
AppPublisher=benwo
DefaultDirName={localappdata}\Programs\Benwo
DisableProgramGroupPage=yes
DisableDirPage=yes
DisableReadyPage=yes
DisableWelcomePage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..\..\out-win
OutputBaseFilename=benwo-win-{#BenwoVer}-setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\benwo.exe
UninstallDisplayName={#App}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
[Messages]
SetupAppTitle=安装
SetupWindowTitle=安装 %1
WizardInstalling=正在安装
InstallingLabel=正在把 [name] 放进你的电脑，几秒就好。
FinishedHeadingLabel=装好了
FinishedLabel=[name] 已经装好。
FinishedLabelNoIcons=[name] 已经装好。
ClickFinish=点「完成」打开它。
ButtonFinish=完成
ButtonNext=下一步
ButtonInstall=安装
ButtonCancel=取消
ButtonBack=上一步
StatusExtractFiles=正在放文件…
StatusCreateIcons=正在放图标…
ExitSetupTitle=先不装了？
ExitSetupMessage=还没装完，现在退出吗？
ConfirmUninstall=要卸载 %1 吗？你的记录会留在电脑里，重装还在。
UninstalledAll=%1 已经卸载。
[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{autoprograms}\{#App}"; Filename: "{app}\benwo.exe"
Name: "{autodesktop}\{#App}"; Filename: "{app}\benwo.exe"
[Run]
Filename: "{app}\benwo.exe"; Description: "打开{#App}"; Flags: nowait postinstall skipifsilent
[UninstallRun]
Filename: "{cmd}"; Parameters: "/C taskkill /IM benwo.exe /F"; Flags: runhidden; RunOnceId: "kill"
[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Benwo"; Flags: uninsdeletevalue dontcreatekey
