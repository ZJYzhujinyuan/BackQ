# BackQ 宣传视频 · 纯代码渲染工程

对应脚本：`../../promo/宣传视频脚本.md`（仅本地保存，`promo/` 已加入 `.gitignore`）

## 成片

输出在 `dist/promo/`：

- `BackQ-Promo-Landscape.mp4` — 1920×1080 / 30fps / 50s / H.264 + AAC
- `BackQ-Promo-Portrait.mp4` — 1080×1920 / 30fps / 40s / H.264 + AAC
- `BackQ-Promo-Poster-Landscape.png` / `BackQ-Promo-Poster-Portrait.png` — 封面帧
- `audio-landscape.wav` / `audio-portrait.wav` — 代码合成的配乐与音效

全部画面由 CoreGraphics/CoreText 逐帧绘制，音频由代码合成，**不使用任何录屏、真人素材或第三方图片/音乐**（仅读取 `design/icon-1024.png` 作为产品图标）。

## 源码

| 文件 | 内容 |
| --- | --- |
| `core.swift` | 绘图基础（圆角/渐变/文本/图标）、键帽、进度环、分段控件、Mock 窗口（某信 / 某 Buddy / 文稿 + 保存弹窗） |
| `main.swift` | 横屏 7 场 + 竖屏 7 场分镜、帧合成、命令行入口 |
| `audio.swift` | 配乐（Am7–Fmaj7–Cmaj7–G6 铺底 + 拨弦）与音效（按键、长按、退出、提示音）合成，输出 WAV |

## 复现命令

以下命令都在**仓库根目录**执行：

```bash
swiftc -O Scripts/promo-video/core.swift Scripts/promo-video/audio.swift Scripts/promo-video/main.swift -o /tmp/backq-render

# 预览单帧
/tmp/backq-render still landscape 20.5 /tmp/frame.png

# 合成音频
/tmp/backq-render audio landscape dist/promo/audio-landscape.wav
/tmp/backq-render audio portrait  dist/promo/audio-portrait.wav

# 渲染成片
/tmp/backq-render raw landscape | ffmpeg -y -f rawvideo -pix_fmt bgra -s 1920x1080 -r 30 -i - \
  -i dist/promo/audio-landscape.wav -c:v libx264 -preset medium -crf 17 -pix_fmt yuv420p \
  -profile:v high -level 4.1 -movflags +faststart -c:a aac -b:a 192k -shortest \
  dist/promo/BackQ-Promo-Landscape.mp4

/tmp/backq-render raw portrait | ffmpeg -y -f rawvideo -pix_fmt bgra -s 1080x1920 -r 30 -i - \
  -i dist/promo/audio-portrait.wav -c:v libx264 -preset medium -crf 17 -pix_fmt yuv420p \
  -profile:v high -level 4.2 -movflags +faststart -c:a aac -b:a 192k -shortest \
  dist/promo/BackQ-Promo-Portrait.mp4
```

依赖：Xcode 命令行工具（Swift 6.4）、ffmpeg。字体为系统 PingFang SC / SF Pro，无需额外字体文件。

## 修改入口

- 改文案/时间点：`main.swift` 中对应 `sceneXxx` 函数（`drawCaption` 的 `from/to` 即字幕起止秒）。
- 改配色/品牌常量：`core.swift` 顶部 `col(0x...)`。
- 改音效时间：`audio.swift` 中 `synthAudio` 的各 `sfxXxx` 调用。
- 竖屏与横屏分镜独立，不是裁切。