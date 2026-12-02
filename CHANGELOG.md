# Changelog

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