# BackQ 项目交接说明

> 交接时间：2026-12-03 · 当前版本：**0.3.1**（已发布）· 仓库工作区干净，`main` 与远端一致

本文件给下一位接手的人（或未来的自己）看：现在是什么状态、怎么构建发布、哪些已经修好、哪些还欠着、哪些路已经走死了别重试。

---

## 1. 关键坐标

| 项目 | 值 |
|---|---|
| 项目根目录 | `/Volumes/TB-2TB/软件开发/还我快捷键` |
| 仓库 | https://github.com/ZJYzhujinyuan/BackQ.git（只用 `ZJYzhujinyuan` 账号） |
| 最新 Release | https://github.com/ZJYzhujinyuan/BackQ/releases/tag/v0.3.1 |
| 发布资产 | `BackQ-0.3.1-arm64.dmg`（562,628 B）+ 同名 `.sha256` |
| SHA256 | `197a4bf241584bc0bdfdb1ed5c7425f84b91c5cfc3ae248d25f400506d1e46ec` |
| 标签 | `v0.3.1` → `13d4718`；之后 README 对齐提交 `0dff118` |
| Bundle ID | `com.julian.backq` |
| 版本字段 | `MARKETING_VERSION = 0.3.1`，`CURRENT_PROJECT_VERSION = 4` |
| 目标平台 | macOS 26.0+ / arm64 / Swift 5 模式 |
| 窗口 | 480×720pt，外层 padding 18，卡片 padding 16 / 圆角 20 |
| 本地化 | 49 keys × 16 语言 = 784 units，0 缺失 |
| 源码规模 | 9 个 Swift 文件，1,558 行 |

历史 Release 全部保留：`v0.1.0`、`v0.1.1`、`v0.2.0`、`v0.3.0`、`v0.3.1`。源码按版本归档在 `Versions/<版本号>/`（0.3.1 为 5.6 MB）。

---

## 2. 代码地图

| 文件 | 行数 | 职责 |
|---|---:|---|
| `BackQ/Core/EventTapController.swift` | 321 | ⌘Q 拦截引擎（专用线程）+ `EngineLifecycle` 启停代次 |
| `BackQ/UI/ContentView.swift` | 381 | 主界面（材质卡片 + 底部玻璃操作条） |
| `BackQ/Core/AppModel.swift` | 208 | 协调器、外观、标准退出与记录 |
| `BackQ/Core/StatusBarController.swift` | 180 | 可选菜单栏状态项（默认关） |
| `BackQ/BackQApp.swift` | 168 | 单窗口场景、关窗仅隐藏、重开路径 |
| `BackQ/Localization/LanguageManager.swift` | 96 | 16 语言即时切换 |
| `BackQ/Core/PermissionManager.swift` | 95 | 辅助功能权限（去重发布 + 条件轮询） |
| `BackQ/Core/AppRuleStore.swift` | 80 | 接管模式与名单，含名称/图标缓存 |
| `BackQ/Core/LoginItemManager.swift` | 29 | 可选开机自启（默认关） |

脚本（**都用 `bash` 调，文件没有执行位**）：

| 脚本 | 用途 |
|---|---|
| `Scripts/build-release.sh` | 构建 + 签名 + 校验 + 打 DMG + 输出 SHA256 |
| `Scripts/run-tests.sh` | 无需辅助功能授权的核心逻辑检查 |
| `Scripts/build-icons.py` | 从 `design/logo-master.svg` 生成 `AppIcon.appiconset` 与界面矢量 Logo |
| `Scripts/generate-localizations.py` | 16 语言 String Catalog 的**单一事实源** |
| `Scripts/make-icon.swift` | 早期图标管线，现已被 `build-icons.py` 取代，保留作参考 |

改文案的正确顺序：**先改 `generate-localizations.py` 的 `T` 字典 → 再 `python3` 重生成 `Localizable.xcstrings`**。直接改 xcstrings 会被下次生成覆盖。

---

## 3. 构建与发布

```bash
R="/Volumes/TB-2TB/软件开发/还我快捷键"
cd "$R"

# 1. 核心逻辑检查（208 + 8 项）
bash Scripts/run-tests.sh

# 2. 改版本号（两处都要改）
#    BackQ.xcodeproj/project.pbxproj: MARKETING_VERSION / CURRENT_PROJECT_VERSION
#    CHANGELOG.md: 把「未发布」段落改成 ## <新版本> (日期)

# 3. 构建 + 签名 + DMG（产物在 dist/）
bash Scripts/build-release.sh

# 4. 发布（GitHub 需要代理）
export HTTPS_PROXY=http://127.0.0.1:7890 HTTP_PROXY=http://127.0.0.1:7890
gh auth switch -h github.com -u ZJYzhujinyuan
git tag -a v<版本> -m "BackQ <版本>"
git push origin main --follow-tags
gh release create v<版本> dist/BackQ-<版本>-arm64.dmg dist/BackQ-<版本>-arm64.dmg.sha256 \
  --title "BackQ <版本>" --notes-file /tmp/notes.md

# 5. 源码归档
mkdir -p Versions/<版本> && git archive HEAD | tar -x -C Versions/<版本>
```

**签名链说明（重要）**

脚本按顺序找身份：`BackQ Dev` → `Apple Development: …(TEAM)` → 都没有才 ad-hoc。签名后强制 `codesign --verify --strict`，失败即中止，不会产出坏包；同时校验只含 arm64、输出 SHA256、跑一次 `spctl` 把真实判定打出来。

本机现有两张证书：

- `BackQ Dev`（自签，`CSSMERR_TP_NOT_TRUSTED` 属正常，签名可用）— 脚本优先用它
- `Apple Development: louisto7@icloud.com (UCH726CX3A)`

**稳定签名的意义**：辅助功能授权绑定签名要求，同一证书重签后授权保留；ad-hoc 每次 cdhash 变化都会让授权失效。这是 0.3.1 换签名的唯一原因。

**未公证**：`spctl` 必然 `rejected`，用户首次要右键 → 打开。这是预期行为，不要当成 bug 修。要彻底解决需要 Developer ID + 公证（见第 6 节）。

---

## 4. 测试

`bash Scripts/run-tests.sh` 跑两组，**都不需要辅助功能授权**：

| 组 | 项数 | 覆盖 |
|---|---:|---|
| `EngineLifecycle` | 208 | 当前代次回报被采用；start 后立刻 stop 的迟到 running 被丢弃；start→stop→start 只有最新生效；同代次 failed 上报；旧代次 failed 被丢弃；200 次连续启停代次不重号 |
| `PermissionManager` | 8 | 新订阅收到一次当前值；10 次相同探测零发布；真变化只发布一次；授权后停轮询；稳定态不再发布；撤销发布一次并恢复轮询 |

做法是把纯逻辑抽成不依赖 CoreGraphics 的类型 / 可注入探测函数，用 `swiftc` 单独编译成命令行程序跑。测试源码在 `Scripts/tests/`。

**已实测但不在脚本里的**（需要真机 GUI，人工复核）：

| 场景 | 结果 |
|---|---|
| 启动 / ⌘N / ⌘W / 再次 open | 1 → 1 → 0（进程存活）→ 1，不会变 2 |
| 状态栏菜单在暂停后 | 标题原地从「暂停接管」变「开启接管」，菜单未重建 |
| DMG 挂载 | `BackQ.app` + `Applications` 软链 + `How to install.txt`，包内版本正确 |
| 线上资产回下载 | SHA256 与本地一致 |

**还没做的验证（欠账）**：真实 ⌘Q 事件注入回归。0.3.0 开发期做过（自建 KeyProbe 探针 + `CGEventPost`），但换成稳定签名后没重跑。装正式包并授权后可补：把探针写进 `excludedBundleIDs` → 重启 → 注入 1 次按下 + N 次 repeat，期望探针收满全部事件、BackQ 接管计数为 0；清空名单后重复，期望探针一条都收不到、BackQ 只记 1 次。**改名单后必须重启 BackQ 才生效。**

---

## 5. 0.3.1 修了什么（对应两份代码审查报告）

| 报告问题 | 处理 | 提交 |
|---|---|---|
| P0-1 自动重复在范围判定前被吞 | 先算 `inScope` 再处理 repeat；范围外完整放行；保留「拦截后 1 秒内吞 repeat」防连锁退出 | `d854328` |
| 启停状态乱序、启用失败被忽略 | 代次编号 + `tapIsEnabled` 复核，失败报 `.failed` | `b285467` `e97c793` |
| `WindowGroup` 自带 ⌘N 开第二窗口 | 改单实例 `Window(id: "main")` | `ce6074e` |
| `mainWindow` 取 `NSApp.windows` 第一个 | 按场景标识匹配、排除面板；重开去掉 0.2s 延时 | `ce6074e` |
| `HideOnCloseProxy.original` 双重弱引用 | 改强持有，回调改为对「正在关闭的那个窗口」生效 | `ce6074e` |
| 权限 1Hz 无条件赋值引发整窗重绘 | 去重发布；授权后停轮询，撤销再恢复 | `08a238f` |
| 名单每行做 LaunchServices 查询 | 按 bundle ID 缓存名称与图标 | `08a238f` |
| 状态栏菜单整体重建 | 只构建一次，按展示快照原地更新 | `2a26177` |
| 退出前不复核 bundleID、计数不看返回值 | 复核目标一致才退出；`已接管 N 次` 只算成功请求 | `887422f` |
| 发布链 `--deep` / ad-hoc / 无校验 | 去 `--deep`、稳定签名、强制校验、输出 SHA256 | `58ab000` |
| `AppIcon.icns` 与文档不一致 | 改资产目录 `AppIcon.appiconset`（10 尺寸） | `13d4718` |

顺手修的：README 版本与安装说明漂移、`design/` 从 28 文件 11 MB 清到 7 项 5.1 MB。

**报告里需要纠正的两处**（别照抄）：

- 报告说「`tapEnable` 返回值被丢弃」——Swift 里 `CGEvent.tapEnable` 返回 `Void`，没有返回值可判。正确做法是调用后用 `CGEvent.tapIsEnabled` 复核。
- 报告说 `appearanceAuto` / `appearanceDark` 是「遗留键应清理」——它们是旧设置的**迁移逻辑**（`AppModel.init` 里读新键失败时回退读旧键），删了会丢老用户的外观选择。
- 报告 B 的「1,550 行 / 2 个脚本」与实际不符，实际是 9 个 Swift 文件 / 5 个脚本。

---

## 6. 已知遗留与风险

| 项 | 现状 | 影响 / 建议 |
|---|---|---|
| 未公证 | 用自签 `BackQ Dev`，`spctl` rejected | 用户首次需右键打开。要消除需 Developer ID 证书 + `notarytool`；脚本已留好身份优先级，换证书即可 |
| 自签证书有效期 | 本机 `BackQ Dev` 有到期日 | 到期后签名失效、授权可能要重来。长期方案同上 |
| `ENABLE_HARDENED_RUNTIME = NO` | pbxproj 里仍是 NO | 发布脚本用 `--options runtime` 补上了，最终二进制确实带硬化运行时（`flags=0x10000`）。但直接用 Xcode 构建的包没有。建议把 pbxproj 改成 YES 统一 |
| 真实 ⌘Q 注入回归 | 未在新签名下重跑 | 见第 4 节步骤，装正式包后补 |
| 无 Xcode 测试 target / CI | 只有 `swiftc` 脚本 | 脚本够用且零依赖；若要 CI，`run-tests.sh` 可直接作为 job |
| `list.running` 死键 | 脚本与 xcstrings 都有，代码 0 引用 | 可删，删前确认没有其他分支引用 |
| `Scripts/make-icon.swift` | 已被取代但仍在仓库 | 保留作参考或删掉，二选一，别两套并存造成误解 |
| 旧 `NSWindow Frame` 键 | UserDefaults 里残留 WindowGroup 时代的窗口位置键 | 无害，系统自己写的；不要手动清理用户 defaults |
| Intel 支持 | 只出 arm64 | 明确不在范围内，脚本会校验架构 |

---

## 7. 设计约束（用户已锁定，别自行更改）

- 英文名 **BackQ**，中文名「还我快捷键」；UI 沉稳，**禁蓝紫渐变**。
- 16 语言，含繁体与阿语 RTL；默认跟随系统，应用内切换即时生效。
- **完全离线**：0 网络、0 磁盘日志，只读 keycode 12 + Command，绝不记录按键内容。
- 不常驻 Dock：关窗即隐藏，后台继续接管。
- **所有控件右对齐**。
- 源码按版本号归档到 `Versions/`。
- README 必须声明「不改变原有软件、无风险、可逆」，且与微信 / 豆包 / WorkBuddy 无任何隶属关系。
- GitHub **只用 `ZJYzhujinyuan`**，绝不关联其他账号。
- 发布物用 **DMG 拖拽安装**，不要 zip。

### 液态玻璃：已否决的方案（别重走）

界面按 Apple HIG 走了「方案 A 严格合规」，当前终态是：

- 内容卡片 = `.regularMaterial` + 0.5pt 发丝边（**不是玻璃**）
- 玻璃**只保留**窗口底部悬浮操作条 `floatingBar`，内层按钮用 `Color.primary.opacity(0.10)` 填充
- 接管范围 = 系统 `.segmented`；外观 = `Picker(.menu)` 三选一（深色 / 浅色 / 系统自动）
- 权限按钮 `.borderedProminent` / `.bordered`；退出 `.bordered` + `.tint(.red)`
- 已删除：`GlassPill`、`AppBackdrop`、全部自加 `.shadow`、自绘渐变底

**验证过的死路**：

1. 给 `Menu` 加 `.buttonStyle(.glass)` → 窗口降级成 `AppKit._NSGlassEffectWindow`，`makeKeyWindow` 返回 NO。**必须避免。**
2. 给原生 segmented / 语言下拉外再包 `glassEffect` → 双层镶边。
3. 卡片用玻璃 + 卡片内胶囊再用玻璃 → HIG 明确禁止，且玻璃无法采样玻璃。
4. 自绘玻璃胶囊按钮、自绘滑块分段 → 用户已否决，被方案 A 取代。

---

## 8. 本机当前状态

`com.julian.backq` 的 UserDefaults：

| 键 | 值 | 说明 |
|---|---|---|
| `takeoverEnabled` | true | 接管总开关 |
| `ruleMode` | global | 全局模式 |
| `excludedBundleIDs` | 空 | 测试用的探针项已移除 |
| `includedBundleIDs` | 微信、QQ | 名单模式预置项 |
| `appearanceMode` | system | 外观跟随系统 |
| `appLanguage` | system | 语言跟随系统 |
| `showStatusBar` | true | 菜单栏图标开 |
| `quitGuardEnabled` | true | ⌘Q 不退出本程序，开 |

清理情况：开发期临时副本（`/tmp/BackQ.app`、`/tmp/BackQTest.app`、`~/Applications/还我快捷键.app`）与探针残留**已全部删除**。`dist/` 里保留正式 `BackQ-0.3.1-arm64.dmg` 与一个标注为 `-dev-` 的中间构建（哈希与线上不同，别误发）。

磁盘占用：`build/` 180 MB、`Versions/` 36 MB、`dist/` 3.2 MB、`design/` 5.1 MB。前三者都在 `.gitignore` 里。

---

## 9. 建议的下一步顺序

1. **补真实 ⌘Q 回归**（第 4 节步骤），确认新签名下拦截行为无回退。
2. **统一硬化运行时**：pbxproj 改 `ENABLE_HARDENED_RUNTIME = YES`，让 Xcode 直接构建的包与发布包一致。
3. **清理死键与旧脚本**：`list.running`、`make-icon.swift` 二选一处理。
4. **考虑 Developer ID + 公证**：这是唯一能同时解决「首次右键打开」和「证书到期」的路径，也是发布链最后一块短板。
5. 有精力再上 CI：`run-tests.sh` 零依赖，直接当 job 跑即可。

---

## 附：两份原始审查报告

- `/Users/zhujinyuan/Doubao/chats/2026-12-03/new-chat-2/BackQ代码审查报告.md`
- `/Users/zhujinyuan/WorkBuddy/2026-12-03-17-35-01/BackQ-代码审查报告-2026-12-03.md`

两份报告的共识（架构清晰、隐私边界真实、本地化无缺失）成立；P0/P1 项已在 0.3.1 全部处理，剩余项见第 6 节。
