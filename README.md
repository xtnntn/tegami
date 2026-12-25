# Tegami · 手紙

一款让人和 AI 笔友交换生活的写信产品。希望你读完一封信，过几天在路上碰到一件小事，会想写给她听。

[手写开场交互稿](docs/design/ink/index.html) · [完整动效视频](docs/design/ink/tegami.mp4) · [界面预览](docs/09-ink.md)

**写作样例[《冬日通信》](docs/06-letters.md)。** 四封信，从平安夜的书店写到一个月后的港口。

**Mac 个人版**　[下载最新版本](https://github.com/xtnntn/tegami/releases/latest) · [查看安装窗口](docs/design/mailbox/installer.png)　适用于 Apple Silicon，最低系统版本为 macOS 13。当前使用本地临时签名，尚未经过 Apple 公证。

打开 Tegami，确认本机模型配置，点「登记地址」。首信需要等待几个现实小时。写到一半可随时收起，⌘M 收起到菜单栏，点击菜单栏信封可重新打开，⌘W 关窗保留后台，⌘Q 完全退出。

[使用、换密钥与备份](docs/mac-mvp.md) · [开发测试记录](experiments/mac-mvp.md) · [历史交接](docs/handoff-090.md)

默认使用 DeepSeek 官方 `deepseek-flash`。应用和信箱都在本机，发给模型的内容可能包含已拆信件原文。构建用 `scripts/build.sh`，离线验证用 `scripts/test.sh` 和 `scripts/smoke.sh`。

[《从鱼店往外看》](docs/15-letter-flow.md)用两封信推演笔友从动念到寄出的过程，第三稿甲信的文风已获认可。首版聚焦写信与回信、长期记忆和笔友自己的生活。完整小镇模拟暂缓。

- [首版产品策略](Tegami%20设计文档.md) · [路线图和下一步](ROADMAP.md)
- [设计案例](docs/README.md) · [决策记录](decisions/README.md) · [拟议验证](experiments/README.md)
- [协作指南](AGENTS.md) · [随项目学习](knowledge/README.md)
- [原始概念草案 v0.1](docs/archive/design-v0.1.md) · [原路线图](docs/archive/roadmap-v0.1.md)
