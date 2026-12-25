# 设计记录

## MVP 开发入口

[Mac 使用与开发说明](mac-mvp.md) · [测试记录](../experiments/mac-mvp.md) · [历史开发交接](handoff-090.md)

[个人原型](../decisions/README.md#072--第一轮由设计者独自体验)　已选[在自己的 Mac 上部署](17-offline-life.md#个人原型的后台放在哪里)，[通过外部 API 推理](17-offline-life.md#模型在哪里生成回信)。各任务独立配置，当前[通过 DeepSeek 官方接口使用 V4.1 Flash](../decisions/README.md#091--开发测试改用-deepseek-官方-v41-flash)。

已选[本机独立配置文件](../decisions/README.md#078--api-密钥保存在本机独立配置文件)保存 API 密钥，采用[独立 Mac 桌面应用](17-offline-life.md#在-mac-上怎样打开信箱)，来信时[只改变 Dock 图标](01-first-contact.md#信到了要提醒吗)。[完全退出时后台停止](17-offline-life.md#按下-command-q-以后)，[重新启动时先开放信箱](17-offline-life.md#重新打开时先看到什么)。

已选[写信与回信并存](11-first-exchange.md#想主动写一封新信时从哪里动笔)。草稿分开[自动保存到本机](10-revisit.md#退出后怎样接着写)，回信可[从全部信件找到原信续写](10-revisit.md#新信到了从哪里找回草稿)，主动写信可[同时保留多封草稿](11-first-exchange.md#新信写到一半还能另起一封吗)。两者都[先封信再寄出](11-first-exchange.md#寄出前要不要先封信)。

相识后[单程邮递 1–3 小时](11-first-exchange.md#相识后每封信在路上走多久)，[同一方向按寄出顺序送达](11-first-exchange.md#连寄两封信时哪封先到)。笔友[自主选择拆信顺序](11-first-exchange.md#她一次取到两封信时先拆哪封)。

## 长期记忆

[三年后，沙发底下的十七个瓶盖](19-memory-context.md)　已确认分层记忆与按需检索，允许模型[从瓶盖联想到宠物再查旧事](19-memory-context.md#怎样从瓶盖想起橘猫)。模型结合多种因素判断[她此刻能想起多少](19-memory-context.md#三年后还记得栗子的名字吗)，程序核对出处并[准备写信材料](19-memory-context.md#只想起毛色时写信模型能看到什么)。

## 离线期间的生活延续

[她开始盼你的信](11-first-exchange.md#她开始盼你的信)　已确认笔友会主动查看信箱，[内心牵挂可以改变生活推演频率](../decisions/README.md#057--内心牵挂可以改变生活推演频率)。

[林夏晚上查了存款吗](18-life-update.md)　从[店长为什么会提到关门](18-life-update.md#店长为什么会提到关门)看事件的前因、[分级审核](18-life-update.md#买伞和关店各要查什么)和[审核未通过时的一次重试](18-life-update.md#书店没有突然倒闭)。

[关掉应用以后，林夏的日子怎么过](17-offline-life.md)　已确认根据笔友的生活状态动态调整推演频率，由[模型建议下次推演时间，程序核对并执行](17-offline-life.md#谁决定下次推演时间)。

## 书信体验与原型范围

[那天晚上没寄的信](16-before-posting.md)　已确认笔友在寄出前可以改变主意。她可能两天后重新写，也可能[几个月后才翻到旧稿](16-before-posting.md#几个月后翻到旧稿)。

[从鱼店往外看 · 一封信从动念到寄出](15-letter-flow.md)　[第三稿甲信](15-letter-flow.md#甲--两封信在路上交错)作为林夏的文风参考。读完可看[寄信时序与后续记忆](15-letter-flow.md#从动念到寄出)。

[书信生成 · 林夏落笔前，AI 能看到什么](14-writing-context.md)　区分她经历过的事和她已经讲过的事。她自己决定[愿意说到哪一步](14-writing-context.md#她愿意说到哪一步)，以及[怎样回应追问](14-writing-context.md#问到她不想谈的事)。

[长期记忆 · 两年后，那碗面是谁的](13-memory.md)　保留历史，[允许遗忘，不允许记错](13-memory.md#想不起猫的名字)。[自行车和鱼干](13-memory.md#自行车和鱼干)写她怎样在送别母亲后重新理解一封旧信。

[书信生成 · 读完你的信，林夏会挑什么讲给你听](12-letter-generation.md)　已选「联想与分享」，允许补充相容的生活细节。对照[一个月后再问那本书](12-letter-generation.md#一个月后再问那本书)和[你没再问起那本书](12-letter-generation.md#你没再问起那本书)。

## 界面设计 · 本轮已结束

[回信时重读旧信](10-revisit.md) · [单文件交互稿](design/ink/Tegami-revisit.html) · [桌面](design/ink/revisit-desktop.png) · [窄屏](design/ink/revisit-mobile.png)

[手写开场与极简界面](09-ink.md) · [交互稿](design/ink/index.html) · [视频](design/ink/tegami.mp4)

此前提案已归档。[纸飞机来信](08-flight.md) · [木桌稿](07-paper-interaction.md)

## 先看信

1. [冬日通信 · 四封信](06-letters.md)　本轮讨论已收尾，现稿保留。参见[文化背景与日常](../decisions/README.md#028--文化背景融入笔友的日常)。[初稿《那棵树》](archive/letters-v1.md)仅供对照。
2. [初次相识](01-first-contact.md)　已确认的等信、读信与回信方式。
3. [首版策略](../Tegami%20设计文档.md) · [验证计划](../experiments/README.md) · [范围变更与旧决定对照](../decisions/README.md#026--首版优先验证书信往来)

## 既有设计与人物案例

以下编号沿用原讨论顺序。案例可用于检查书信是否可信，表内的“已确认”记录当时的选择。居民模拟、人格计算与日程系统的首版范围以决策 026 为准。

| 原编号 | 议题 | 历史记录 |
| --- | --- | --- |
| 01 | [用户怎样认识第一位笔友](01-first-contact.md) | 已完成首次通信的文字推演。已确认[陌生居民先写信](../decisions/README.md#003--陌生居民先寄来第一封信)、[投递时间](../decisions/README.md#004--注册后随机等待几个小时收到第一封信)、[空信箱提示](../decisions/README.md#005--空信箱只暗示可能有人来信)、[笔友自主通信](../decisions/README.md#006--笔友按自己的性格和意愿维持通信)和[邮政投递进度](../decisions/README.md#007--寄信人只看见邮政投递进度) |
| 02 | [用户没有来信的一周](02-world-time.md) | 已确认[等速时间](../decisions/README.md#008--现实与虚拟世界等速同步)、[小镇时区](../decisions/README.md#009--小镇固定采用所在地时区)、[邮戳](../decisions/README.md#010--邮戳保留寄信地当地时间)、[居民模拟粒度](../decisions/README.md#011--其他居民默认简化模拟重要居民可逐步升级)、[初始核心成员](../decisions/README.md#012--固定核心成员与动态升级并存)、[多维度升级](../decisions/README.md#013--综合多个维度判断居民是否升级)和[动态降级](../decisions/README.md#014--初始核心成员和后来升级的居民均可动态降级)。 |
| 03 | [人物的成长经历与自我认识](03-character-origins.md) | 已确认[混合生成](../decisions/README.md#015--混合生成人物的相识前经历)、[成年特征自由演化](../decisions/README.md#016--成年特征完全自由演化)、[先天气质与后天塑造](../decisions/README.md#017--先天气质与后天塑造)、[分层改变](../decisions/README.md#018--气质能力和自我效能感分层改变)、[客观结果与主观归因](../decisions/README.md#019--客观结果与主观归因共同影响成长)、[来信的长期影响](../decisions/README.md#020--用户来信的影响可以长期积累)和[自然表达](../decisions/README.md#021--笔友自然表达来信的影响)。 |
| 04 | [林夏的周日下午](04-daily-choices.md) | 已确认[长期目标、日程计划与即时需求共同影响行动](../decisions/README.md#022--长期目标日程计划与即时需求共同影响行动)和[承诺由人物自己权衡](../decisions/README.md#023--承诺的分量由人物自己判断)。 |
| 05 | [失约之后的关系](05-relationships.md) | 已确认[多维度关系与具体经历共同影响判断](../decisions/README.md#024--多维度关系与具体经历共同影响判断)和[通过有针对性的经历重建信任](../decisions/README.md#025--通过有针对性的经历重建信任)。 |
