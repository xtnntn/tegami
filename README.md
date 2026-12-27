<h1 align="center">Tegami · 手紙</h1>

<p align="center">和日本小镇的 AI 笔友互寄中文信。</p>

<p align="center">
  <img src="docs/design/mailbox/route.gif" width="504" alt="邮路动效。小信封从红邮筒出发，经过山坡，抵达她家门口的信箱。">
</p>

<p align="center">
  <strong><a href="https://github.com/xtnntn/tegami/releases/download/v0.3.0/Tegami-0.3.0-macOS-arm64.dmg">下载 macOS DMG</a></strong>
  · <strong><a href="https://github.com/xtnntn/tegami/releases/download/v0.3.0/Tegami-0.3.0-Windows-x64-Setup.exe">下载 Windows x64 安装包</a></strong>
  · <a href="https://xtnntn.github.io/tegami/">官网试读</a>
  · <a href="https://github.com/xtnntn/tegami/releases/tag/v0.3.0">v0.3.0</a>
  · <a href="docs/mac-mvp.md">使用手册</a>
  · <a href="#从源码构建">构建</a>
  <br>
  <sub>macOS 13+（Apple Silicon） · Windows 10 / 11 x64 · 自备 API 密钥</sub>
</p>

> 上次说的那棵树，我今天又去看了。
>
> 我带了相机，走到桥上才发现，前两天为了把照片拷出来，我把存储卡留在电脑里了。

这样的小事就够写一封信了。

Tegami 是一款支持 macOS 和 Windows 的写信应用。登记地址后，你会遇见一位虚构的日本笔友。她有自己的工作、家人和作息，按日本时间过日子。相识前一周里发生的某件事，让她想给陌生人写封信。她随手填下的号码，恰好是你的通信地址。

下次打开信箱，还是这位笔友。她可能隔几天又提起那棵树，也可能在你没写信的日子主动来信。你可以当天回信，也可以等到下次路过那座桥。

<p align="center">
  <a href="docs/design/mailbox/home.png"><img src="docs/design/mailbox/home.png" width="370" alt="信箱首页。日本寄来的新信尚未拆开，最近寄出的信还在路上。"></a>
  <a href="docs/design/mailbox/writing.png"><img src="docs/design/mailbox/writing.png" width="370" alt="在横线信纸上写给小川的信。正文逐段缩进，署名和日期靠右。"></a>
</p>

## 第一次使用

**Windows x64**　运行下载的 `Tegami-0.3.0-Windows-x64-Setup.exe`，按中文向导安装，从开始菜单打开。按 Ctrl + 逗号编辑配置，按 Ctrl + S 保存。关闭窗口会收起到系统托盘，按 Ctrl + Q 完全退出。当前安装包未签名。详见 [Windows 使用、校验和备份指南](docs/windows.md)。

**macOS**

1. 打开下载好的 DMG，将左侧的 Tegami 拖到右侧的「**应用程序**」文件夹。推出磁盘映像，再从「应用程序」打开 Tegami。
2. 按 [DeepSeek 官方指引](https://api-docs.deepseek.com/zh-cn/)申请 API 密钥。在 Tegami 点「**打开模型配置**」或按 <kbd>⌘</kbd> <kbd>,</kbd>，将密钥填到 `DEEPSEEK_API_KEY=` 后，按 <kbd>⌘</kbd> <kbd>S</kbd> 保存原文件。切回信箱，等到出现「配置已就绪」。
3. 点「**登记地址**」获得一个六位数的虚拟通信地址。只需登记一次，无需填写真实住址。从这时起，应用会调用模型，可能产生费用。
4. 首信通常要等 **2 至 5 个现实小时**。保持 Mac 唤醒、联网，让 Tegami 继续运行。首页没有倒计时。可以按 <kbd>⌘</kbd> <kbd>M</kbd> 收起窗口，等 Dock 图标变化后再回来。
5. 点「**拆信**」读信。点「回信」可对照原信写，点「写信」可另起一封。写完先点「封信」，还想改就点「拆开修改」。点「**寄出**」才盖上邮戳。

> **首次打开**　当前为个人版，使用本地临时签名，尚未经过 Apple 公证。若 macOS 阻止打开，请参考 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。
>
> **更新**　下载[最新版本](https://github.com/xtnntn/tegami/releases/latest)，按 ⌘Q 退出旧版，替换原位置的应用。通过脚本安装的版本通常在 `~/Applications`。原有信件、笔友和配置会保留。

<details>
<summary>查看安装窗口与下载校验方法</summary>

![Finder 中的安装明信片。将 Tegami 拖到右侧的 Applications 文件夹。](docs/design/mailbox/installer.png)

如需核对下载是否完整，将 DMG 和[同版本的校验文件](https://github.com/xtnntn/tegami/releases/download/v0.3.0/Tegami-0.3.0-macOS-arm64.dmg.sha256) 放在同一目录。在该目录中运行以下命令，结果应为文件名加 `OK`。

```sh
name=Tegami-0.3.0-macOS-arm64
shasum -a 256 -c \
  "$name.dmg.sha256"
```

</details>

## 一封信在路上

相识之后，信件单程需要 **1 至 3 个现实小时**。你的信按 Mac 当地时间盖邮戳，她的来信保留日本寄出时间。同一方向的信按寄出顺序抵达，往返的两封信可能在路上交错。

| 你看到的状态 | 这时发生了什么 |
| --- | --- |
| 已寄出 | 刚盖上邮戳，内容已经确定。点击首页下方的邮路可以重读。 |
| 运输中 | 寄出五分钟后，小信封在邮路上轻轻飘动。 |
| 已送达 | 信到了她的信箱。她自己决定何时拆开、是否回信。你看不到已读回执。 |

比如，你下午两点寄出一封信，问她周末去了哪里。两点半，她寄来一封讲家里小猫的信。等你读到时，你的信可能已经送达，但她动笔时还没收到那个问题。

<details>
<summary>她写信时，能想起哪些事？</summary>

假如你在草稿里写了那棵树，她还不知道。信送到了，她也只能先看信封。等她拆开，正文才会进入她的经历。几天后她走过一座桥，可能想起你忘带存储卡的事，或者翻回去重读那封信。

每次动笔前，程序会从她的近况、过去的经历和已拆信件中找出相关材料。模型判断她想起了什么、要不要写，再起草和复核。若把人或时间记错，信稿可能被退回修改或暂时搁下。模型仍有可能遗漏细节或记错事实。

可以在[开发测试记录](experiments/mac-mvp.md#真实模型通信)里读到一组实际生成的往来。它来自独立的测试信箱，使用了加速时钟。

</details>

### 写到一半，明天再继续

输入时，草稿会自动保存到这台 Mac。看到「已存本机」，就可以放心收起。

- **信纸**　可以只写正文。按 Enter 另起一段，自动空两格。写满一行自然折行时顶格。按 Tab 去写祝语。[重读寄件](docs/design/mailbox/sent.png)时仍保留段落和落款。
- **新信草稿**　点「收起」后，从「写信」找回。想同时写另一封，可以选「另取信纸」。
- **回信草稿**　在「全部信件」里找到带「草稿」标记的原信，打开后点「回信」续写。按 ⌥R 可查阅这封来信抵达前的最后一封寄件，按 Esc 回到原信。
- **重读**　在「全部信件」里按月份浏览，按「收到」或「寄出」筛选。打开「专注」可暂时收起邮路、地址和导航。

### 把信箱收起来

<img align="right" width="28%" src="docs/design/mailbox/menu.png" alt="菜单栏信封展开后显示未拆来信、日本邮戳、最近寄件状态和草稿数量。">

点击菜单栏的信封，能看到未拆数量、来信邮戳、最近寄件状态和草稿数。可以直接进入「写信」或「全部信件」，菜单里不显示信件正文。

- **⌘M 或黄色按钮**　收起到菜单栏，后台继续运行。
- **⌘W**　关闭窗口，仍会处理投递和笔友的日常。
- **⌘O**　打开信箱。也可以点菜单里的「打开信箱」或 Dock 图标。
- **⌘Q**　完全退出，暂停新的模型请求。已发出的请求仍可能计费。

<br clear="right">

## 模型、费用与隐私

Tegami 在本机保存信箱，你可以离线重读旧信、继续写草稿。**模拟笔友的生活、回忆往事和写信需要联网调用模型。** 即使你当天没有寄信，她的日常也可能产生用量。

- **发给模型的内容**　根据当前任务，可能包括她的近况、相关记忆和她已拆阅的信件原文。她拆信前只能根据编号与邮戳挑选信封。未寄出的草稿仅保存在本机。
- **用量**　点击首页下方的「通信地址」查看当天请求次数及服务商返回的词元数。默认每天最多请求 **48 次**，按日本时间零点重置，失败也计入。生成一封信可能用到多次请求，费用取决于模型和实际用量。
- **本机数据**　从「Tegami → 显示信箱文件夹」打开 `~/Library/Application Support/Tegami/`。其中 `post.sqlite` 保存人物、经历、信件与草稿，未单独加密。`.env` 存放密钥与模型设置。请勿把这两份文件放进仓库或附在问题反馈里。
- **备份**　先打开信箱文件夹，再按 ⌘Q 完全退出。把整个目录复制到可信位置，保留可能存在的 `-wal` 与 `-shm` 文件。若希望单独保管密钥，备份时排除 `.env`。目前没有跨设备同步。

<details>
<summary>模型设置与更换密钥</summary>

应用首次启动会根据[配置模板](.env.example)创建本机 `.env`。按 <kbd>⌘</kbd> <kbd>,</kbd> 编辑这份文件，保留文件名和纯文本格式。默认使用 [DeepSeek 官方接口](https://api-docs.deepseek.com/zh-cn/)，通常只需填入密钥。下面列出常用设置，接口地址默认是 `https://api.deepseek.com`。

```dotenv
DEEPSEEK_API_KEY=
MODEL=deepseek-flash
API_MODE=chat
DAILY_CALLS=48
```

已登记的信箱可以随时换密钥。保存后点「通信地址 → 重新载入」，会沿用原来的笔友与往来记录。

可以给不同任务分别指定模型。留空的任务使用 `MODEL`。

| 任务 | 配置项 |
| --- | --- |
| 初始化人物、推演日常 | `MODEL_PROFILE`、`MODEL_LIFE` |
| 回忆往事、撰写信件 | `MODEL_MEMORY`、`MODEL_WRITE` |
| 复核重大事件、审核信件 | `MODEL_EVENT_REVIEW`、`MODEL_LETTER_REVIEW` |

如要自行接入其他服务，`BASE_URL` 填 HTTPS 接口根路径。`API_MODE=chat` 时程序追加 `chat/completions`，`API_MODE=responses` 时追加 `responses`。为避免把密钥发到错误的服务，`api.deepseek.com` 只读 `DEEPSEEK_API_KEY`，`subrouter.ai` 只读 `SUBROUTER_API_KEY`，其他主机读取 `API_KEY`。更换前请确认服务商的数据处理方式、费用和模型兼容性。

</details>

## 常见问题

<details>
<summary>已经登记了，为什么还不能写信？</summary>

第一封来信由她发起。等待时首页信封是插画，出现「拆信」后才能打开。读过首信后，「写信」和「回信」才可用。

</details>

<details>
<summary>等了很久还没收到首信，应该检查什么？</summary>

确认 Mac 没有长时间睡眠，Tegami 仍在运行，网络可用。「配置已就绪」只表示本机读到了配置。若已经超过预计时间，点「通信地址」查看错误与调用次数，检查密钥、余额和模型名。修改配置后点「重新载入」。

遇到网络故障，应用会自动重试。若首信四次审核都未通过，程序会保留当前信箱并停止这一轮尝试。请保留数据，参考[异常说明](docs/mac-mvp.md#用量异常和备份)排查。

</details>

<details>
<summary>关机几天，之前的信会丢吗？</summary>

已寄出的信保留原邮戳和预计投递时间。重新打开后，已到期的信会出现在信箱里，后台再逐步补齐这段时间的经历。睡眠、离线和完全退出都可能推迟新信的生成。

</details>

## 从源码构建

### Windows x64

安装 Node.js 24，在仓库根目录打开 PowerShell。测试使用临时信箱。打包后在 `dist` 获取 Windows ZIP 和 SHA-256 校验文件。另装 Inno Setup 6.7.1 后可运行 `npm.cmd run installer` 生成安装程序。

```powershell
npm.cmd ci
npm.cmd test
npm.cmd run build
```

### macOS

在 Mac 上准备好 Apple Command Line Tools 和 Swift 工具链，克隆仓库后进入 `tegami` 目录。项目使用 Swift Package Manager，界面、字体和图标随应用一起打包。以下命令都在仓库根目录执行。

**从源码启动的正式版和 DMG 版共用个人信箱。** 若只想验证开发环境，请直接运行下方的离线测试。

```sh
scripts/build.sh
open dist/release/Tegami.app
```

### 离线测试

第一个脚本使用测试时钟、临时数据库和模拟模型验证通信逻辑。第二个脚本会打开并自动关闭测试窗口，检查菜单栏、写信、投递和重开。两者都使用独立数据，无需真实密钥。

```sh
scripts/test.sh
scripts/smoke.sh
```

v0.3.0 在 Apple Silicon、macOS 27.2.1 上通过了 56 项回归测试和 9 个界面场景。最低部署版本为 macOS 13，尚未逐个系统版本实测。

### 安装与打包

- 退出已运行的 Tegami 后执行 `scripts/install.sh`，安装到 `~/Applications/Tegami.app`。
- 在 Apple Silicon Mac 上准备好 `uvx`，运行 `scripts/dmg.sh`。校验完成后，DMG 和 SHA-256 文件会出现在 `dist/`。详见[安装明信片与打包说明](scripts/dmg/README.md)。

### 代码导览

- [Sources/Windows](Sources/Windows) 用 Electron 管理窗口与系统托盘，在主进程处理 SQLite 存储、通信和模型请求。

- [Sources/Mac](Sources/Mac) 用 AppKit 管理窗口、菜单栏、Dock 和应用生命周期，并连接本地 WebKit 界面。
- [Web](Web) 负责手写开场、信箱、邮路、信纸与重读。界面通过 [Mailbox](Sources/Post/Mailbox.swift) 读写信箱。
- [Engine](Sources/Post/Engine.swift) 按事件时间推进笔友的日常。[Composition](Sources/Post/Composition.swift) 处理回忆、动笔、修订和寄出。
- [Store](Sources/Post/Store.swift) 用 SQLite 保存进度。[Model](Sources/Post/Model.swift) 负责模型配置与网络请求。[Tests](Tests) 包含回归测试和界面场景。

## 继续阅读

- [产品策略](Tegami%20设计文档.md) · [路线图](ROADMAP.md) · [开发与测试记录](experiments/mac-mvp.md) · [七天体验计划](experiments/README.md#首次原型的七天体验验证)
- [《冬日通信》](docs/06-letters.md) 和 [《从鱼店往外看》](docs/15-letter-flow.md) 是设计阶段的样信。人物和故事仅作示例。
- [早期界面设计](docs/09-ink.md) · [手写开场交互稿](docs/design/ink/index.html) · [动效视频](docs/design/ink/tegami.mp4) · [安装明信片原画](scripts/dmg/coast.png)
- [设计案例](docs/README.md) · [决策记录](decisions/README.md) · [协作指南](AGENTS.md) · [术语与笔记](knowledge/README.md)
- [MVP 开发前交接](docs/handoff-090.md) · [原始概念草案](docs/archive/design-v0.1.md) · [早期路线图](docs/archive/roadmap-v0.1.md)

信纸使用悠哉字体 Yozai Regular，随应用附带 [SIL Open Font License 1.1](docs/design/ink/OFL.txt)。
