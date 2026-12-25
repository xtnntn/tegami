# Tegami 安装明信片

![Finder 中的安装窗口](../../docs/design/mailbox/installer.png)

在 Apple Silicon Mac 的项目根目录运行 `scripts/dmg.sh`。打包在 macOS 27.2.1 上验证，需要 Apple Command Line Tools 和 `uvx`。第一次运行会获取 `dmgbuild 2.0.0`，这些工具只用于构建。

脚本在独立目录生成正式应用，从应用包读取版本号和架构，输出 `dist/Tegami-<版本>-macOS-arm64.dmg` 和同名的 `.sha256` 文件。发布前先运行 `scripts/test.sh` 和 `scripts/smoke.sh`。脚本会校验磁盘映像，只读挂载后检查签名、文件内容和「应用程序」链接。最后在 Finder 打开成品，确认图标和箭头对齐，海岸线完整显示。

## 插画和排版

[海边原画](coast.png) 由内置 imagegen 生成，未使用参考图。[安装卡](card.html) 复用 [Tegami 的手写笔画](../../Web/ink.js) 和悠哉字体。右上角的邮戳随版本变化。WebKit 渲染 720 × 480 和 1440 × 960 两张图，打包时合成支持 Retina 的 TIFF。两个图标由 Finder 显示，在 [settings.py](settings.py) 中调整位置。

## 原画提示词

```text
Use case: illustration-story
Asset type: Original full-bleed stationery artwork for a Japanese pen-pal app's Mac installation window. Only the blank illustrated paper itself, seen exactly face-on. Wide landscape, aspect ratio 3:2, preferably 1536 by 1024.
Composition is critical. The upper TWO THIRDS and the entire center of the sheet are absolutely untouched warm ivory-white paper, a very subtle fine natural paper grain. Nothing at all at the top. All the illustrated detail hugs the BOTTOM EDGE in a slender panoramic strip, as if a Japanese illustrator painted a delicate watercolor footer in a letter. The tiny scene only fills the lowest 25 to 30 percent of the canvas. In the center it dips even lower, to leave an expanse of blank paper for writing.
Illustration: A quiet Japanese seaside village in warm late afternoon, with a distinctive traditionally shaped cylindrical vermilion Japanese postbox on a narrow stone roadside in the near lower left, about one fifth of the frame height, slim cap, horizontal mail slot and a small white 〒 postal mark. A few delicate wildflowers around its base, a short guard rail. A single slender utility pole at the extreme left with gently drooping wires toward the houses. Look across a calm pale blue-green bay with a pinprick white fishing boat, a hazy blue distant headland and tiny off-white ripples of light toward the center. Cluster of charming little off-white wooden Japanese homes with muted indigo tile roofs framed by green pines on the sloping shoreline at the lower right. A couple of tiny gulls low above the bay. The blank unpainted paper is the sky.
Style: Sophisticated hand-inked architectural travel sketch with transparent Japanese watercolor washes, beautiful restrained brushwork, dark teal hairline drawing, natural muted greens and blues with a few warm orange-red accents. Intimate, airy, nostalgic, lovingly observed, quiet and minimal. Edges of the watercolor feather naturally into the white of the paper. Sharp enough for a small Retina illustration.
Avoid all words, writing and numbers, except the tiny 〒 mark. No people, logos, border, postmark, envelope, interface, buttons, arrows, stationery props, table, folds or shadows. No tint or paint at the top. No mockup, only the flat paper filling the frame.
```
