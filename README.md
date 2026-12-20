# 还我快捷键 · BackQ

<p align="center">
  <img src="design/icon-1024.png" width="160" alt="BackQ logo" />
</p>

<p align="center">
  <b>把 ⌘Q 还给用户。</b>按一下，立即正常退出当前应用。<br/>
  <em>Take ⌘Q back. One press quits.</em>
</p>

<p align="center">
  macOS 26.0+ · Apple Silicon (arm64) · MIT · 完全离线 / Fully offline
</p>

---

## 为什么需要它

微信、豆包、WorkBuddy 等不少国产 Mac 应用把 `⌘Q` 改成了"长按才能退出"，而且不提供任何自定义入口。肌肉记忆按下的那一下，变成了一次无效的等待。

**BackQ 把 `⌘Q` 的原始语义还给你**：按一下，当前应用立即走标准退出流程——就像从 Dock 右键退出一样干净利落。

## 功能（0.3.3）

- **⌘Q 接管引擎**：系统级拦截精确的 `⌘Q`（不影响 `⌘⇧Q`、`⌘⌥Q` 等其他组合），代为发送标准退出请求。目标应用自己的"未保存更改"等确认弹窗**完全保留**，绝不强杀。
- **两种接管范围**：
  - 全局模式（默认）：对所有前台应用生效，可配置排除名单；
  - 名单模式：仅对名单内应用生效（预置微信、QQ，其他应用可从"运行中的应用"一键添加，自动读取真实 Bundle ID）。
- **保护名单**：BackQ 自身与系统进程（loginwindow、Dock）永不接管。
- **16 语言界面**：简体中文、繁體中文、English、日本語、한국어、Français、Deutsch、Español、Português (Brasil)、Italiano、Русский、العربية（RTL 镜像）、ไทย、Tiếng Việt、Bahasa Indonesia、Türkçe。默认跟随系统显示语言（zh-TW/zh-HK/zh-MO 自动归一为繁体），也可在应用内手动切换，**即时生效、无需重启**。
- **液态玻璃（Liquid Glass）界面** 与 Q 键帽图标。
- **可选开机自启**（默认关闭，完全由你决定）。
- **可选静默启动**（默认关闭）：开机自启后不显示窗口，接管在后台继续；手动打开应用仍正常显示窗口。
- **关窗后不占 Dock**：关闭窗口即隐藏，Dock 图标消失，`⌘Q` 接管在后台继续；从访达/启动台再次打开即恢复窗口。总开关关闭时 `⌘Q` 立即恢复系统原行为。
- **可选菜单栏状态图标**（默认关闭）：显示接管状态，并提供显示主窗口、暂停/继续、退出的快捷入口。
- **可选「⌘Q 不退出本程序」**（默认关闭）：防止误按 `⌘Q` 或习惯性退出让接管悄悄停摆；退出用界面按钮或菜单栏菜单。

## 工作原理

1. 通过公开的 `CGEventTap` API 在会话事件流上监听 keyDown；
2. 命中精确 `⌘Q` 时吞掉该按键事件（应用内的"长按检测"根本收不到按键），并忽略长按自动重复，避免连环退出；
3. 对前台应用调用 `NSRunningApplication.terminate()`——标准退出请求，等效 Dock 右键退出。

**不注入任何进程、不修改任何其他应用的文件、不需要关闭 SIP、不使用私有 API。**

## 安全与隐私承诺

- **完全离线**：整个代码库没有任何网络 API，无遥测、无更新检查、无上传。附 `PrivacyInfo.xcprivacy` 隐私清单。
- **不是键盘记录器**：事件回调只判断"键码 = Q 且修饰键 = ⌘"这一个组合，其余事件原样放行；不读取、不存储任何按键内容。
- **会话记录仅存内存**：接管计数与最近记录不写盘，退出即清空。
- **只走标准退出**：永不使用 `forceTerminate`，尊重每个应用自己的保存与确认流程。
- 全部设置仅保存在本机 `UserDefaults`。

## 不改动原有软件 / 免责声明

- **不修改任何原有软件**：BackQ 不注入进程、不读写其他应用的文件、不修改它们的代码、配置或偏好设置，也不改变它们原有的快捷键与退出逻辑。它只是监听一次按键，然后替前台应用发出系统标准的退出请求（等同于你自己点 Dock 右键 → 退出）。
- **无风险、可逆**：不开机自启、关掉窗口/退出应用即完全停止；从 `/Applications` 删除即彻底移除，系统恢复原状，无残留后台进程或系统改动。唯一使用的系统能力是辅助功能权限，用途仅限监听 `⌘Q` 这一个组合键。
- **与任何第三方产品无关**：BackQ 是独立开发的开源项目，与腾讯微信（WeChat）、豆包（Doubao）、WorkBuddy 及其各自的开发公司、母公司、关联企业**没有任何隶属、合作、授权、赞助或背书关系**。README 与发布说明中提到这些产品名称，仅用于说明"哪些应用自带长按 ⌘Q 等门槛"这一兼容场景；相关名称与商标归各自权利人所有。BackQ 不针对、不破解、不绕过任何产品的安全机制，也不代表这些产品对自身行为的任何态度。

## 安装

1. 从 Releases 下载 `BackQ-x.y.z-arm64.dmg`，双击打开磁盘映像。
2. 把窗口里的 **BackQ** 拖到旁边的 **Applications** 文件夹（拖一下即可，无需解压或安装器）。
3. 首次打开：右键 → 打开（本地构建为 ad-hoc 签名，未公证；从源码构建 likewise）。
4. 按应用内引导授予**辅助功能（Accessibility）权限**：系统设置 → 隐私与安全性 → 辅助功能 → 启用 BackQ。这是拦截按键的唯一必需权限。授权生效后应用监听系统通知**即时刷新，无需重启**。

## 权限与代码签名（重要）

macOS 把辅助功能授权绑定到应用的**代码签名要求（code signing requirement）**：

- **ad-hoc 签名**（`codesign --sign -`）的要求是纯 cdhash——每次重新构建都会变化，导致已授予的权限失效。表现为：系统设置里开关是开的，应用却仍提示待授权。此时需在系统设置中移除旧记录后重新授权。
- **稳定签名身份**：授权要求变为"Bundle ID + 证书指纹"，跨重建保持不变，**一次授权长期有效**。开发期推荐创建一个本地自签证书（仅存于你的登录钥匙串，不进入仓库）：

```bash
openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
  -keyout key.pem -out cert.pem -subj "/CN=BackQ Dev" \
  -addext "basicConstraints=critical,CA:FALSE" \
  -addext "keyUsage=critical,digitalSignature" \
  -addext "extendedKeyUsage=critical,codeSigning"
# macOS 钥匙串兼容的 PKCS12 封装（LibreSSL 默认算法会被拒绝）
openssl pkcs12 -export -inkey key.pem -in cert.pem -out backq-dev.p12 \
  -passout pass:changeit -name "BackQ Dev" \
  -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1
security import backq-dev.p12 -k ~/Library/Keychains/login.keychain-db \
  -P changeit -T /usr/bin/codesign
```

`Scripts/build-release.sh` 检测到名为 `BackQ Dev` 的本地签名身份时自动优先使用，其次用 Apple Development，都没有才回退 ad-hoc。**下载 Release 的普通用户不受影响**：从 0.3.0 升级到 0.3.1 需要重新授权一次（签名身份变了），此后同一证书的版本升级会保留授权。

## 从源码构建

要求：macOS 26+（Apple Silicon）、Xcode 26+。

```bash
# 一键构建 + 签名（优先本地 BackQ Dev 身份，否则 ad-hoc）+ 生成 DMG
./Scripts/build-release.sh

# 或手动
xcodebuild -project BackQ.xcodeproj -scheme BackQ -configuration Release build
```

修改文案后重新生成 16 语言 String Catalog：

```bash
python3 Scripts/generate-localizations.py
```

重新生成图标（程序化、符合 Apple 图标规范）：

```bash
# 需要 cairosvg：DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib python3 Scripts/build-icons.py
# 直接写入 Assets.xcassets/AppIcon.appiconset（10 个尺寸，逐个按目标像素渲染）
python3 Scripts/build-icons.py
```

图标遵循《Apple App 图标 AI 设计规范》（HIG 2026-10-28）：交付**全幅、未遮罩、硬边的分层扁平图形**——背景层与前景组见 `design/layers/`，可直接导入 Icon Composer；圆角遮罩与液态玻璃高光/折射由**系统**渲染，素材不烘焙任何光效。母题为两个实心圆角矩形重叠构成的键帽（深度靠不透明度），加品牌助记符“Q”的字体轮廓；三个中性色，通过 32px 与单色可辨自检。

## 项目结构

```
BackQ/
├── BackQApp.swift            # 入口，关窗仅隐藏、后台继续接管
├── Core/
│   ├── EventTapController.swift   # ⌘Q 拦截引擎（专用线程）
│   ├── AppModel.swift             # 协调器 + 标准退出
│   ├── PermissionManager.swift    # 辅助功能权限
│   ├── AppRuleStore.swift         # 模式与名单（UserDefaults）
│   └── LoginItemManager.swift     # 可选开机自启
├── Localization/             # LanguageManager + 16 语言 String Catalog
├── UI/                       # 液态玻璃主窗口
└── Assets.xcassets/          # AppIcon.appiconset（程序化生成的 10 个尺寸）+ 界面矢量 Logo
```

## 已知限制

- 全局模式会覆盖个别应用赋予 `⌘Q` 的自定义语义——这正是本项目的目的；如有顾虑请使用名单模式或排除名单。
- 构建未经过 Apple 公证，首次打开需要右键 → 打开；介意的用户可自行从源码构建。
- 为保证辅助功能授权在升级后继续有效，发布包使用稳定的签名身份（同一证书重签）；ad-hoc 签名会在每次升级后使授权失效。
- 因沙盒限制（`terminate()` 与事件拦截均要求非沙盒），不上架 Mac App Store，分发渠道为 GitHub Releases。
- 0.1 仅支持 Apple Silicon；Intel 支持不在当前范围。

## 许可证

[MIT](LICENSE) © 2026 Julian and BackQ contributors

---

# BackQ (English)

**Take ⌘Q back.** Some Mac apps (WeChat, Doubao, WorkBuddy, …) replace the standard `⌘Q` quit with a forced "hold to quit" gesture and offer no way to customize it. BackQ restores the original semantics: one press quits the frontmost app through the standard quit path — exactly like Dock → Quit.

- Intercepts **only** the exact `⌘Q` combination via the public `CGEventTap` API, then calls `NSRunningApplication.terminate()`. Each app's own save/confirm dialogs are preserved; nothing is ever force-quit.
- Two scopes: all apps (default, with exclusions) or a managed list (WeChat/QQ preset; add any running app). BackQ itself and system processes are never intercepted.
- **16 languages**, follow-system by default, instant in-app switching, Arabic RTL.
- Liquid Glass UI, Q-keycap icon, optional launch-at-login and silent launch (both off by default). When silent launch is on, starting at login keeps the window hidden in the background; opening the app manually still shows it. Closing the window removes BackQ from the Dock while interception keeps running; reopen from Finder/Launchpad, or from the optional menu bar status icon (also off by default), which adds show-window / pause / quit actions and an optional "⌘Q never quits BackQ" guard.
- **Fully offline**: zero network APIs, no telemetry, no uploads. Not a keylogger — the tap inspects one key combination and nothing else; the session log lives in memory only.
- No process injection, no file modification of other apps, no SIP changes, no private APIs.

## No modification of other software / Disclaimer

- **It changes nothing in the apps you quit.** BackQ does not inject into processes, does not read or write other apps' files, code, settings or preferences, and does not alter their shortcuts or quit logic. It observes one key press and asks the frontmost app for a standard system quit — the same thing you get from Dock → Quit.
- **No risk, fully reversible.** No daemon, no background agent beyond the app itself; close the window or quit and interception stops instantly. Delete it from `/Applications` and nothing is left behind — no system modifications, no leftovers. The only system capability used is Accessibility, scoped to observing the single `⌘Q` combination.
- **Not affiliated with any third-party product.** BackQ is an independent open-source project with **no affiliation, partnership, authorization, sponsorship or endorsement** by/for Tencent WeChat, Doubao, WorkBuddy, or their respective companies, parents or affiliates. Those names appear only to describe the compatibility scenario (apps that gate `⌘Q` behind a "hold to quit" gesture); all names and trademarks belong to their owners. BackQ does not target, crack or bypass any product's security mechanisms, and says nothing about those products' own policies.

Requires macOS 26.0+ on Apple Silicon and the Accessibility permission. Build with `./Scripts/build-release.sh` (Xcode 26+). MIT licensed.

**Signing note:** macOS binds the Accessibility grant to the app's code-signing requirement. Ad-hoc signatures change cdhash on every rebuild and invalidate the grant; a local self-signed `BackQ Dev` identity (creation steps in the Chinese section above) keeps the grant stable across rebuilds, and the build script prefers it automatically. End users grant once per downloaded release.