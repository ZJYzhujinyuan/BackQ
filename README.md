# 还我快捷键 · BackQ

<p align="center"><img src="design/icon-1024.png" width="132" alt="BackQ" /></p>

按一次 `⌘Q`，向目标应用发送正常退出请求。保留应用自己的保存和确认流程。

**0.3.4 · macOS 26.0+ · Apple Silicon · English / 简体中文 / 繁體中文 · MIT**

[项目主页](https://github.com/ZJYzhujinyuan/BackQ) · [下载已发布版本](https://github.com/ZJYzhujinyuan/BackQ/releases) · [版本记录](CHANGELOG.md) · [English](#english)

## 安装与授权

1. 从 Releases 下载同一版本的 `BackQ-x.y.z-arm64.dmg` 和 `.dmg.sha256`，放在同一文件夹。可在该目录执行 `shasum -a 256 -c BackQ-x.y.z-arm64.dmg.sha256`，替换为实际文件名。
2. 双击打开 DMG，将左侧 BackQ 拖到右侧“应用程序”文件夹。升级前先在旧版中点“退出 BackQ”。推出镜像后从“应用程序”打开。
3. 当前分发包使用本地 BackQ Dev 自签身份，未经过 Apple 公证。请核对来源和摘要。若系统阻止打开，参阅 [Apple 对未知开发者应用的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。
4. 在“系统设置 → 隐私与安全性 → 辅助功能”中允许 BackQ。返回应用确认显示“接管中”。如仍未生效，点“重新检测”或“重试”。签名或安装位置变化可能需要重新授权。

**升级提示**　旧版删除应用时可能同时改动两份名单，请分别检查原有设置。新版保留现存配置，不会自动补回已删除的项目。曾选择其他语言的用户改为跟随系统，找不到支持的语言时显示英文。

## 使用

- 默认全局接管，可设排除名单。也可切换到“仅名单”，从运行中的应用添加。两份名单独立保存。BackQ 不会向自身、Dock 和 loginwindow 发送退出请求。
- BackQ 按当前键盘布局识别 ⌘Q。普通输入和额外的 Shift、Option、Control、Fn 组合照常传递。每次按住只请求一次退出，未知布局或无效目标不主动退出应用。
- **关窗只隐藏窗口，接管继续运行。** 再次打开应用或用可选的菜单栏图标唤回。点击“暂停接管”恢复原行为，点击“退出 BackQ”结束进程。可选的自身 ⌘Q 保护只在接管运行时生效。
- **静默启动**默认关闭。开启后，手动冷启动和登录启动均不显示窗口或 Dock 图标，也不在后台弹出授权对话框。再次打开可显示窗口。开机自启是独立选项，若待批准请在系统登录项设置中允许。
- 界面可选择 English、简体中文、繁體中文或跟随系统。窗口底部和“关于”面板均提供项目链接。
- 使用 `NSRunningApplication.terminate()` 请求正常退出。目标仍可拒绝退出或询问是否保存。“已发送退出请求”只表示请求送达。全局模式会覆盖应用自定义的 ⌘Q 行为，按需使用排除名单。

## 隐私和卸载

接管在本机运行。无遥测、上传或自动更新。主动点击项目链接才会调用默认浏览器。事件监听器读取键码、修饰键和重复标志来判断组合，不记录输入文本。应用保存本机偏好，计数与最近记录仅在会话内保留，系统日志不写入接管目标名称、进程号或 Bundle ID。

卸载前关闭开机自启并退出 BackQ，再从“应用程序”移除。可按需在系统设置中移除辅助功能授权，本地偏好可能保留。BackQ 不注入进程，不修改第三方应用的文件、设置或代码。与微信、QQ、豆包、WorkBuddy 等产品及其开发商没有隶属或背书关系。

## 构建和检查

需要 macOS 26+、Apple Silicon 和支持该 SDK 的 Xcode。以下命令在含 `BackQ.xcodeproj` 的目录运行。

```bash
bash Scripts/run-tests.sh
xcodebuild -project BackQ.xcodeproj -scheme BackQ -configuration Release build
```

修改文案后运行 `python3 Scripts/generate-localizations.py`。应用图标来自 `design/logo-master.svg`，需要更新时使用安装了 cairosvg 的 Python 运行 `Scripts/build-icons.py`。仅将应用源码和随包资源放进 Xcode 自动同步的 `BackQ/` 目录。

制作安装镜像需要 Python 3、MiSans Regular / Medium / Demibold 字体和 macOS 磁盘工具。若字体未注册，设置 `MISANS_DIR` 指向字体文件夹。字体只用于构建背景，镜像不附带字体文件。

```bash
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r Scripts/requirements-dmg.txt
bash Scripts/build-release.sh --dev
```

开发镜像使用 ad-hoc 签名，文件名带 `-dev`，重建后可能要重新授权。正式维护者运行 `bash Scripts/build-release.sh`，脚本检查指定签名身份，缺失或不唯一时中止。签名由本机钥匙串提供，不要将证书私钥或凭据放入项目。构建后会复核签名、硬化运行时、架构、版本、应用语言和安装布局，输出 DMG 与 SHA256 至 `dist/`。在 `Versions/<版本号>` 布局下使用工作区的共享 `dist/`。

## English

BackQ sends a standard quit request when you press Command-Q. Save and confirmation dialogs remain under the target app’s control. Global mode supports exclusions. List mode only affects the apps you select. The two lists are saved independently.

Download the DMG and its checksum from [Releases](https://github.com/ZJYzhujinyuan/BackQ/releases). Verify the download, drag BackQ onto the folder on the right, then launch it from Applications and grant Accessibility permission. The distribution build is self-signed and has not been notarized by Apple. An upgrade may require a new permission grant.

Closing the window keeps interception running. Pause to restore normal shortcuts or choose Quit BackQ to exit. Optional silent launch hides the window on both manual and login launches. Open BackQ again to show settings. Launch at login is a separate setting. English, Simplified Chinese and Traditional Chinese are supported.

No telemetry or keystroke logging. Session history stays in memory. The project link opens in your browser only when clicked. Disable launch at login and quit before removing the app. Local preferences and permission entries may remain.

[MIT License](LICENSE)
