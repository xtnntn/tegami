[Setup]
AppId=Tegami.Mailbox
AppName=Tegami
AppVersion={#Version}
AppPublisher=Tegami
AppPublisherURL=https://xtnntn.github.io/tegami/
AppSupportURL=https://github.com/xtnntn/tegami/blob/main/docs/windows.md
AppUpdatesURL=https://github.com/xtnntn/tegami/releases
VersionInfoVersion={#Version}.0
DefaultDirName={localappdata}\Programs\Tegami
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableDirPage=auto
WizardStyle=modern
WizardImageFile={#Work}\postcard.png
WizardSmallImageFile={#Work}\Tegami\resources\app\normal.png
SetupIconFile={#Work}\Tegami.ico
UninstallDisplayIcon={app}\Tegami.exe
OutputDir={#Work}
OutputBaseFilename=Tegami-{#Version}-Windows-x64-Setup
Compression=lzma2/normal
SolidCompression=yes
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "zh"; MessagesFile: "{#Work}\ChineseSimplified.isl"

[Messages]
WelcomeLabel1=欢迎安装 Tegami
WelcomeLabel2=一封从日本小镇寄来的信，或许正等着你拆开。%n%n安装后，请准备自己的模型 API 密钥。登记地址后，模型服务可能产生费用。%n%n如果你已经在使用 Tegami，请先从系统托盘退出。更新会保留原来的信件、草稿和配置。
FinishedLabel=你的信箱准备好了。%n%n从开始菜单打开 Tegami，点击「打开模型配置」，填好密钥并保存，再回来登记通信地址。%n%n关闭窗口后，信箱会留在系统托盘。右键信封图标可完全退出。
ConfirmUninstall=要卸载 Tegami 吗？%n%n卸载后，本机的信件、草稿和模型密钥仍会保留。

[Tasks]
Name: "desktopicon"; Description: "在桌面创建快捷方式"; Flags: unchecked

[Files]
Source: "{#Work}\Tegami\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\Tegami"; Filename: "{app}\Tegami.exe"; AppUserModelID: "Tegami.Mailbox"
Name: "{userdesktop}\Tegami"; Filename: "{app}\Tegami.exe"; AppUserModelID: "Tegami.Mailbox"; Tasks: desktopicon

[Run]
Filename: "{app}\Tegami.exe"; Description: "打开 Tegami"; Flags: postinstall nowait skipifsilent
