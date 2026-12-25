# Changelog

## 0.3.4（2026-12-25，build 7）

- 新增项目链接，位于“关于”面板、应用菜单和主窗口底部。界面仅保留 English、简体中文和繁體中文，其他旧选择迁移到跟随系统。
- 静默启动覆盖手动和登录冷启动，默认关闭。开启时不创建窗口或弹出权限对话框，重新打开应用或使用状态菜单可显示设置。
- 按 Command 对应的实际键位识别 Q，修复法语、Dvorak 布局误拦。监听释放事件，以每次按压为单位处理重复。普通输入不查询前台进程。
- 授权变更直接使用新值。无效目标不改投其他应用，退出前复核原进程。停用后丢弃旧请求，监听恢复失败可重试。会话记录不输出目标身份到系统日志。
- 两份名单独立移除，登录项区分待批准与失败状态。升级后建议检查旧名单是否曾被误删。
- 新的简体中文 MiSans 拖拽安装窗口。固定分发签名身份，开发构建独立命名。检查成品签名、硬化运行时、架构、三语资源及本机路径。

## 0.3.3 (2026-12-20)

- 新增「静默启动」选项（默认关闭）：开启后，开机自启后不显示窗口，也不占用 Dock，⌘Q 接管仍在后台工作；手动打开应用仍正常显示窗口。开关位于设置卡「开机自启」下方，16 语言文案同步（`settings.silentLaunch` / `settings.silentLaunchHint`）。
- 修正：系统禁用事件监听（`tapDisabledByTimeout` / `tapDisabledByUserInput`）且重新启用失败时，引擎此前只上报失败、没有清理 tap / runLoopSource / 线程状态，之后 `reconfigure()` 会卡在 `guard tap == nil` 无法恢复，界面还误显示「已暂停」。现在失败分支通过 `fail()` 完整清理并停掉监听线程；界面与菜单栏显示「引擎不可用」并提供「重试」入口（`status.unavailable` / `status.unavailableHint` / `action.retry`）。
- 修正：⌘Q 判定优先读取 keyDown 事件携带的目标进程（`.eventTargetUnixProcessID`），取不到时再回退 `NSWorkspace.frontmostApplication`，避免快速切换前台应用时的竞态。
- 测试：把 ⌘Q 判定逻辑抽成不依赖 CoreGraphics 的纯函数 `QuitDecisionEngine`，新增 `Scripts/tests/decision/main.swift` 决策矩阵回归（37 项：精确 ⌘Q / 修饰键、全局与名单范围、排除与保护名单、自身退出保护、长按重复、接管后 1 秒防连锁退出窗口等）；`bash Scripts/run-tests.sh` 现为 208 + 10 + 37 项全部通过。
- 修正：会话记录文案「已退出」/「Quit」改为「已发送退出请求」/「Quit requested」等（16 语言同步）；`terminate()` 返回 `true` 只代表退出请求已送达，目标应用仍可能弹出保存确认。
- 构建：Xcode 工程 Debug / Release 均开启 `ENABLE_HARDENED_RUNTIME = YES`，与发布脚本的 `--options runtime` 保持一致；版本号 0.3.3（build 6）。

## 0.3.2 (2026-12-18)

- 修正：启动时辅助功能已经授权的情况下，权限管理器仍会常驻一个 1 Hz 轮询定时器。现在 `startPolling()` 只在未授权时启动定时器；已授权启动时只安装系统通知与激活事件观察者，不再空转。`Scripts/run-tests.sh` 增加「启动即已授权 → 不启动轮询」回归检查（PermissionManager 检查 8 → 10 项）。
- 构建：发布脚本生成的 `.sha256` 改为只写 DMG 文件名。此前写入本机绝对路径，下载者把 DMG 与 `.sha256` 放在同一目录执行 `shasum -a 256 -c` 会找不到文件。v0.3.1 已发布的 `.sha256` 资产也已按同样格式更正。
- 仓库：`.gitignore` 忽略本地宣传片工作目录 `promo/`（约 16 GB 的渲染中间产物与成片，不进入版本库）；新增 `Scripts/promo-video/` 纯 Swift 渲染工程并修正其 README 路径与图标路径（改为相对仓库根目录）。

## 0.3.1 (2026-12-03)

- 修正：按住 ⌘Q 的自动重复事件此前在范围判定之前被吞掉，导致被排除/受保护应用的长按退出失效。现在先判定范围，范围内只吞重复、范围外完整放行。
- 修正：主窗口改为单实例场景（`Window` 取代 `WindowGroup`），⌘N 不再开第二个窗口，也就不会出现“隐藏了一个、另一个还留在屏幕上、Dock 图标却消失”的错位。
- 修正：关窗代理改为强持有 SwiftUI 原来的 delegate。`NSWindow.delegate` 本身是弱引用，之前代理里又用弱引用保存它，形成双重弱引用，转发回调可能随时断掉。
- 修正：查找主窗口不再靠“`NSApp.windows` 里的第一个”，改为按场景标识匹配并排除面板；重新打开窗口也不再靠 0.2 秒延时猜测。
- 发布脚本：去掉已废弃的 `--deep`；优先使用稳定的本机签名身份（`BackQ Dev` 或 Apple Development），只有在完全没有证书时才退回 ad-hoc，并在签名后 `codesign --verify --strict` 验证、打印 TeamIdentifier、校验 arm64、输出 DMG 的 SHA256 文件。稳定签名让辅助功能授权在升级后继续有效，不必每次重新授权。
- 修正：按下 ⌘Q 后到真正发送退出请求之间隔着主线程调度，进程号可能已被别的应用复用。现在退出前用 bundle ID 复核目标一致，不一致就放弃；`已接管 N 次` 也只统计 `terminate()` 真正返回成功的那次，失败会记在最近记录里而不是假成功。
- 修正：菜单栏状态项原来在任何模型变化（包括“已接管 N 次”）时都整体重建菜单，正在展开的菜单会被打断。现在菜单只构建一次，仅在状态、权限、语言变化时原地更新标题与图标，内容相同则不更新。
- 修正：辅助功能权限探测每秒都无条件写回状态，哪怕结果没变也会触发整窗重绘。现在只在结果变化时发布，并在授权完成后停掉 1Hz 轮询，改由系统通知与激活事件兜底；权限被撤销时再自动恢复轮询。
- 修正：名单每一行渲染都会做一次 LaunchServices 查询（取名字和图标）。现在按 bundle ID 缓存解析结果，滚动和重绘不再反复打系统接口。
- 新增：`Scripts/run-tests.sh`，无需辅助功能授权即可跑事件引擎启停代次的检查。
- 修正：事件监听启停状态可能错乱（旧的“运行中”回报覆盖新的“已停止”）。启停现在带代次编号，过期回报一律丢弃；`tapEnable` 后用 `tapIsEnabled` 复核，失败则如实报“不可用”，不再假装接管中。

## 0.3.0 (2026-12-03)

- 新增外观菜单：设置卡「外观」下拉提供深色 / 浅色 / 系统自动三选一，默认浅色。
- 新增窗口底部悬浮操作条（Liquid Glass）：常驻显示接管状态，随时暂停/恢复接管。
- 界面改用矢量图标，发布包体积明显减小；所有按钮与控件统一右对齐。
- 按 Apple Liquid Glass 规范重构层级：内容卡片改用标准材质，玻璃只保留窗口底部的悬浮操作条；卡片内控件改为填充色与系统 bordered 按钮，接管范围回归系统 segmented，移除自绘阴影与装饰性玻璃。
- 发布物改为 DMG：打开后把 BackQ 拖进 Applications 即可，不再提供 zip。
- README 新增「不改动原有软件 / 免责声明」章节：明确 BackQ 不注入进程、不读写其他应用的文件与配置、不改变其快捷键与退出逻辑，仅发送系统标准退出请求；卸载后系统恢复原状。
- 明确 BackQ 为独立开源项目，与腾讯微信、豆包、WorkBuddy 及其关联公司无任何隶属、合作、授权或背书关系；名称仅用于说明兼容场景。

- README: new "No modification of other software / Disclaimer" section — BackQ does not inject, does not touch other apps' files or preferences, and only sends standard system quit requests; uninstalling leaves nothing behind.
- Explicitly independent from Tencent WeChat, Doubao, WorkBuddy and their affiliates — names are used only to describe the compatibility scenario.

## 0.2.0 (2026-12-03)

- 关窗后**不再保留在 Dock**：窗口隐藏、Dock 图标消失、⌘Q 接管继续在后台运行；从访达/启动台再次打开或点菜单栏图标即恢复窗口。
- 新增**菜单栏状态图标**（默认关闭）：显示「接管中/已暂停/待授权」，可一键显示主窗口、暂停或继续接管、退出 BackQ。
- 新增 **「⌘Q 不退出本程序」开关**（默认关闭）：开启后 ⌘Q 对 BackQ 自身无效（会提示音），避免误按或习惯性退出导致接管悄悄停摆；退出请用界面「退出 BackQ」按钮或菜单栏菜单。
- 16 语言文案同步（新增 6 条、更新关窗提示）。

- Closing the window now **removes BackQ from the Dock**: the window hides, the Dock icon disappears and ⌘Q interception keeps running in the background. Reopen from Finder/Launchpad or the menu bar icon.
- New **menu bar status icon** (off by default): live state (active / paused / permission needed) with show window, pause/resume and quit.
- New **"⌘Q never quits BackQ" switch** (off by default): ⌘Q is ignored while BackQ is frontmost (with a beep), so an accidental quit cannot silently stop the takeover. Quit from the in-app "Quit BackQ" button or the menu bar menu.
- All 16 languages updated (6 new keys, revised close hint).

## 0.1.1 (2026-12-03)

- 行为修正：关闭窗口现在**仅隐藏窗口**，⌘Q 接管在后台继续（仍无常驻菜单栏）；完全退出用 ⌘Q 或 Dock 右键→退出，点 Dock 图标或再次启动即恢复窗口。
- 16 语言的关窗提示文案同步更新。

- Behavior fix: closing the window now **only hides it**; ⌘Q interception continues in the background (still no menu-bar residency). Quit fully with ⌘Q or Dock → Quit; reopen via Dock click or relaunch.
- Close-window hint updated in all 16 languages.

## 0.1.0 (2026-12-02)

首个公开版本 / First public release.

- ⌘Q 接管引擎：系统级事件拦截精确 ⌘Q，向前台应用发送标准退出请求，跳过"长按 ⌘Q"门槛；保留目标应用自身的保存/确认流程，绝不强杀。
- 两种模式：全局接管（默认，可设排除名单）/ 仅名单内应用（预置微信、QQ，可从运行中应用一键添加）。
- 保护名单：BackQ 自身与系统进程永不接管。
- 辅助功能权限引导：状态检测、一键跳转系统设置、自动刷新。
- 16 语言界面：简体中文、繁體中文、English、日本語、한국어、Français、Deutsch、Español、Português (Brasil)、Italiano、Русский、العربية（RTL）、ไทย、Tiếng Việt、Bahasa Indonesia、Türkçe；默认跟随系统，手动切换即时生效。
- 液态玻璃（Liquid Glass）主窗口与 Q 键帽图标；无常驻菜单栏，关窗即退出。
- 可选开机自启（SMAppService，默认关闭）。
- 完全离线：零网络 API、无遥测、无上传；会话记录仅存内存。
- MIT 开源，arm64 / macOS 26.0+。

---

- ⌘Q takeover engine: intercepts exact ⌘Q system-wide and sends a standard quit request to the frontmost app, bypassing "hold ⌘Q" gates while preserving each app's own save/confirm dialogs. Never force-quits.
- Two scopes: all apps (default, with exclusions) or listed apps only (WeChat/QQ preset; add any running app).
- Protected processes: BackQ itself and core system processes are never intercepted.
- Accessibility permission onboarding with live status.
- 16-language UI, follow-system by default, instant manual switching, Arabic RTL.
- Liquid Glass window and Q-keycap icon; no menu-bar residency; closing the window quits.
- Optional launch-at-login (off by default).
- Fully offline: zero network APIs, no telemetry, no uploads; session log is memory-only.
- MIT licensed, arm64 / macOS 26.0+.