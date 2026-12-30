# Tegami · Windows x64

[下载 Windows x64 安装包](https://github.com/xtnntn/tegami/releases/download/v0.4.4/Tegami-0.4.4-Windows-x64-Setup.exe) · [SHA-256 校验文件](https://github.com/xtnntn/tegami/releases/download/v0.4.4/Tegami-0.4.4-Windows-x64-Setup.exe.sha256) · [产品主页](https://xtnntn.github.io/tegami/)

适用于 Windows 10 / 11 x64，无需安装 Node.js 或 Swift。安装包未做 Windows 代码签名。请从本仓库的 Release 下载，可用文末命令核对文件。

## 第一次使用

1. 运行 `Tegami-0.4.4-Windows-x64-Setup.exe`，根据中文向导安装。程序默认安装在 `%LOCALAPPDATA%\Programs\Tegami`，只供当前用户使用。可选桌面快捷方式。安装后从开始菜单打开 Tegami。
2. 点击「打开模型配置」或按 Ctrl + 逗号。记事本会打开本机的 `.env`。在 `DEEPSEEK_API_KEY=` 后填自己的密钥，按 Ctrl + S 保存原文件。切回信箱，等待「配置已就绪」。
3. 点击「登记地址」获得六位数虚拟地址。从这时起，应用会调用模型，可能产生费用。即使暂时不写信，笔友的日常也可能产生用量。默认上限为每天 48 次，按日本时间结算。点击「通信地址」可查看用量和错误。
4. 首信通常需要 2 到 5 个现实小时。让电脑保持唤醒、联网，程序可以留在系统托盘。拆开首信后就能回信、另写新信或浏览「全部信件」。后续投递单程通常为 1 到 3 小时。

模型配置、服务商密钥选择和通信内容见[模型、费用与隐私](../README.md#模型费用与隐私)。请勿把密钥、数据库或个人信件上传到仓库或问题反馈中。

## 窗口和托盘

- 单击任务栏通知区域的信封可打开信箱。若未看到图标，请展开隐藏的图标。再次运行程序也会唤回原窗口。
- 右键信封能查看未拆数、邮戳、最近寄件状态和草稿数，以及进入「写信」「全部信件」、打开模型配置和信箱文件夹。
- 最小化、关闭窗口、Ctrl + M 或 Ctrl + W 都会收起到托盘，后台继续处理投递与日常。按 Ctrl + Q 或选托盘菜单的「退出 Tegami」完全退出。已发出的请求仍可能计费。
- 回信时，Alt + R 查阅上次寄件，Esc 回到原信。写信时可按 Tab 切换栏位。看到「已存本机」后可收起草稿。
- Windows 原生文本框在输入多段正文时可能只显示首段缩进。原文保留实际换行，寄件重读会逐段缩进。

## 备份、升级和卸载

从 0.4.4 起，可从托盘右键菜单或「通信地址 → 本机信箱」点击「检查更新」。点击后才会连接 GitHub，不发送信件或模型密钥。确认有更新且 x64 安装包可用后，点「下载 Windows 版」在浏览器中下载，按下方升级步骤安装。从 0.3.0 升级时，请先使用本页顶部的下载链接。

右键托盘图标，选择「显示信箱文件夹」。信箱位于 `%LOCALAPPDATA%\Tegami\`，正式版和源码启动共用此目录。

| 文件 | 用途 |
| --- | --- |
| `post.sqlite` | 笔友、经历、信件、草稿及用量，未单独加密 |
| `.env` | 模型设置和密钥，明文保存 |
| `Runtime\` | 桌面运行环境和窗口缓存，无需备份 |

先完全退出再备份，同时复制可能存在的 `post.sqlite-wal` 和 `post.sqlite-shm`。密钥可单独保管。没有自动同步。

- **升级**　按 Ctrl + Q 完全退出，运行新版安装程序。使用过便携版的用户也可直接安装，同一 Windows 用户会沿用原有信箱。
- **卸载**　完全退出后，在「设置 → 应用」找到 Tegami，选择卸载。卸载只移除应用和快捷方式，信箱和明文密钥仍保存在上述数据目录中。

## 从源码构建

在 Windows x64 上安装 Node.js 24 和 npm。在仓库根目录用 PowerShell 执行以下命令。

```powershell
npm.cmd ci
npm.cmd test
npm.cmd run build
```

上面的命令生成便携 ZIP，完整解压后运行 `Tegami\Tegami.exe`。如需生成安装包，请另装 Inno Setup 6.7.1，在仓库根目录运行 `npm.cmd run installer`。自定义安装位置时，将环境变量 `ISCC` 指向 `ISCC.exe`。构建会从 Inno Setup 上游仓库获取经哈希校验的简体中文翻译。

测试会启动隔离的窗口和模拟信箱，在 `.build` 下保留截图。无需真实密钥。`npm.cmd start` 用于日常运行，会打开个人信箱。

安装包和便携版各有独立的 SHA-256 校验文件。请在安装包与校验文件所在的目录（源码构建时为 `dist`）运行以下命令，核对两行哈希值是否一致，忽略大小写。

```powershell
(Get-FileHash .\Tegami-0.4.4-Windows-x64-Setup.exe -Algorithm SHA256).Hash
Get-Content .\Tegami-0.4.4-Windows-x64-Setup.exe.sha256
```

[Windows 桌面代码](../Sources/Windows)使用 Electron 主进程管理窗口、托盘、SQLite 和模型请求。沙盒页面仅通过预加载脚本发送信箱操作。Windows 版单独实现了 Swift 版的通信逻辑，修改通信规则时请同步检查两端。[构建脚本](../scripts/windows/stage.mjs)从 `Sources/Post/World.swift` 读取提示词，打包同一套 Web 界面、字体和授权文件。
