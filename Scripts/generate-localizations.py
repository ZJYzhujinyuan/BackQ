#!/usr/bin/env python3
"""Generate and validate the English and Simplified/Traditional Chinese catalogs."""
import json
import os
import re
import sys

LANGS = ["en", "zh-Hans", "zh-Hant"]
T = {
    "app.title": {
        "en": "BackQ",
        "zh-Hans": "还我快捷键",
        "zh-Hant": "還我快捷鍵"
    },
    "app.tagline": {
        "en": "Take ⌘Q back — one press quits.",
        "zh-Hans": "把 ⌘Q 还给用户，按一下立即退出",
        "zh-Hant": "把 ⌘Q 還給使用者，按一下立即結束"
    },
    "status.active": {
        "en": "Active",
        "zh-Hans": "接管中",
        "zh-Hant": "接管中"
    },
    "status.paused": {
        "en": "Paused",
        "zh-Hans": "已暂停",
        "zh-Hant": "已暫停"
    },
    "status.needsPermission": {
        "en": "Permission needed",
        "zh-Hans": "待授权",
        "zh-Hant": "待授權"
    },
    "status.unavailable": {
        "en": "Engine unavailable",
        "zh-Hans": "引擎不可用",
        "zh-Hant": "引擎不可用"
    },
    "status.unavailableHint": {
        "en": "Listener or keyboard layout unavailable. Check permissions and input source, then retry.",
        "zh-Hans": "监听或键盘布局不可用。请检查权限和输入法后重试。",
        "zh-Hant": "監聽或鍵盤佈局無法使用。請檢查權限和輸入法後重試。"
    },
    "action.enable": {
        "en": "Enable",
        "zh-Hans": "开启接管",
        "zh-Hant": "開啟接管"
    },
    "action.pause": {
        "en": "Pause",
        "zh-Hans": "暂停接管",
        "zh-Hant": "暫停接管"
    },
    "action.retry": {
        "en": "Retry",
        "zh-Hans": "重试",
        "zh-Hant": "重試"
    },
    "status.closeHint": {
        "en": "Closing the window keeps BackQ running. Open BackQ again to show this window.",
        "zh-Hans": "关窗后 BackQ 继续在后台运行。再次打开应用即可显示主窗口。",
        "zh-Hant": "關閉視窗後 BackQ 仍會在背景執行。再次打開應用程式即可顯示主視窗。"
    },
    "permission.title": {
        "en": "Accessibility permission required",
        "zh-Hans": "需要辅助功能权限",
        "zh-Hant": "需要輔助使用權限"
    },
    "permission.body": {
        "en": "BackQ intercepts ⌘Q and sends a standard quit request to the frontmost app. It recognizes only this one key combination and never records keystrokes.",
        "zh-Hans": "BackQ 拦截 ⌘Q 并代为向前台应用发送标准退出请求。仅识别这一个组合键，绝不记录任何按键内容。",
        "zh-Hant": "BackQ 攔截 ⌘Q 並代為向前景應用程式發送標準結束請求。僅辨識這一個組合鍵，絕不記錄任何按鍵內容。"
    },
    "permission.openSettings": {
        "en": "Open System Settings",
        "zh-Hans": "打开系统设置",
        "zh-Hant": "打開系統設定"
    },
    "permission.recheck": {
        "en": "Check again",
        "zh-Hans": "重新检测",
        "zh-Hant": "重新偵測"
    },
    "permission.granted": {
        "en": "Granted",
        "zh-Hans": "已授权",
        "zh-Hant": "已授權"
    },
    "scope.title": {
        "en": "Scope",
        "zh-Hans": "接管范围",
        "zh-Hant": "接管範圍"
    },
    "scope.global": {
        "en": "All apps",
        "zh-Hans": "全局",
        "zh-Hant": "全域"
    },
    "scope.list": {
        "en": "Listed apps",
        "zh-Hans": "仅名单",
        "zh-Hant": "僅名單"
    },
    "scope.global.hint": {
        "en": "Applies to all foreground apps except excluded and protected apps.",
        "zh-Hans": "对所有前台应用生效，排除名单和受保护应用除外。",
        "zh-Hant": "對所有前景應用程式生效，排除名單和受保護的應用程式除外。"
    },
    "scope.list.hint": {
        "en": "Applies only to apps in the list.",
        "zh-Hans": "仅对名单内应用生效",
        "zh-Hant": "僅對名單內應用程式生效"
    },
    "list.excluded": {
        "en": "Excluded apps",
        "zh-Hans": "排除应用",
        "zh-Hant": "排除應用程式"
    },
    "list.included": {
        "en": "Managed apps",
        "zh-Hans": "接管名单",
        "zh-Hant": "接管名單"
    },
    "list.add": {
        "en": "Add app",
        "zh-Hans": "添加应用",
        "zh-Hant": "新增應用程式"
    },
    "list.empty": {
        "en": "No apps yet. Use “Add app”.",
        "zh-Hans": "暂无应用，点击“添加应用”",
        "zh-Hant": "尚無應用程式，點擊「新增應用程式」"
    },
    "list.remove": {
        "en": "Remove",
        "zh-Hans": "移除",
        "zh-Hant": "移除"
    },
    "session.title": {
        "en": "This session",
        "zh-Hans": "本次会话",
        "zh-Hant": "本次工作階段"
    },
    "session.count": {
        "en": "%@ takeovers",
        "zh-Hans": "已接管 %@ 次",
        "zh-Hant": "已接管 %@ 次"
    },
    "log.title": {
        "en": "Recent",
        "zh-Hans": "最近记录",
        "zh-Hant": "最近紀錄"
    },
    "log.empty": {
        "en": "No events yet",
        "zh-Hans": "暂无记录",
        "zh-Hant": "尚無紀錄"
    },
    "log.quit": {
        "en": "Quit requested",
        "zh-Hans": "已发送退出请求",
        "zh-Hant": "已傳送結束請求"
    },
    "log.failed": {
        "en": "Failed",
        "zh-Hans": "退出失败",
        "zh-Hant": "結束失敗"
    },
    "settings.title": {
        "en": "Settings",
        "zh-Hans": "设置",
        "zh-Hant": "設定"
    },
    "settings.appearance": {
        "en": "Appearance",
        "zh-Hans": "外观",
        "zh-Hant": "外觀"
    },
    "settings.dark": {
        "en": "Dark",
        "zh-Hans": "深色",
        "zh-Hant": "深色"
    },
    "settings.light": {
        "en": "Light",
        "zh-Hans": "浅色",
        "zh-Hant": "淺色"
    },
    "settings.auto": {
        "en": "System",
        "zh-Hans": "系统自动",
        "zh-Hant": "系統自動"
    },
    "settings.appearanceHint": {
        "en": "Choose dark, light, or follow the system.",
        "zh-Hans": "选择深色、浅色，或者跟随系统外观。",
        "zh-Hant": "選擇深色、淺色，或跟隨系統外觀。"
    },
    "settings.statusBar": {
        "en": "Menu bar status icon",
        "zh-Hans": "菜单栏状态图标",
        "zh-Hant": "選單列狀態圖示"
    },
    "settings.statusBarHint": {
        "en": "Off by default. Shows takeover state and quick actions in the menu bar.",
        "zh-Hans": "默认关闭。在菜单栏显示接管状态与快捷操作。",
        "zh-Hant": "預設關閉。在選單列顯示接管狀態與快速操作。"
    },
    "settings.quitGuard": {
        "en": "⌘Q never quits BackQ",
        "zh-Hans": "⌘Q 不退出本程序",
        "zh-Hant": "⌘Q 不結束本程式"
    },
    "settings.quitGuardHint": {
        "en": "Only while interception is active. Quit from this window or the menu bar.",
        "zh-Hans": "仅在接管中生效。可通过下方按钮或菜单栏退出。",
        "zh-Hant": "僅在接管中生效。可透過下方按鈕或選單列結束。"
    },
    "action.quitApp": {
        "en": "Quit BackQ",
        "zh-Hans": "退出 BackQ",
        "zh-Hant": "結束 BackQ"
    },
    "statusbar.showWindow": {
        "en": "Show main window",
        "zh-Hans": "显示主窗口",
        "zh-Hant": "顯示主視窗"
    },
    "settings.launchAtLogin": {
        "en": "Launch at login",
        "zh-Hans": "开机自启",
        "zh-Hant": "開機時啟動"
    },
    "settings.launchHint": {
        "en": "Off by default. Entirely your choice.",
        "zh-Hans": "默认关闭，完全由你决定",
        "zh-Hant": "預設關閉，完全由你決定"
    },
    "settings.silentLaunch": {
        "en": "Silent launch",
        "zh-Hans": "静默启动",
        "zh-Hant": "靜默啟動"
    },
    "settings.silentLaunchHint": {
        "en": "Start in the background without a window or Dock icon. Open BackQ again to show settings.",
        "zh-Hans": "启动时不显示窗口或程序坞图标。再次打开 BackQ 即可显示设置。",
        "zh-Hant": "啟動時不顯示視窗或 Dock 圖示。再次打開 BackQ 即可顯示設定。"
    },
    "language.title": {
        "en": "Language",
        "zh-Hans": "语言",
        "zh-Hant": "語言"
    },
    "language.system": {
        "en": "Follow system",
        "zh-Hans": "跟随系统",
        "zh-Hant": "跟隨系統"
    },
    "footer.offline": {
        "en": "Fully offline · No uploads · MIT open source",
        "zh-Hans": "完全离线 · 无上传 · MIT 开源",
        "zh-Hant": "完全離線 · 無上傳 · MIT 開源"
    },
    "footer.version": {
        "en": "Version %@",
        "zh-Hans": "版本 %@",
        "zh-Hant": "版本 %@"
    },
    "protected.note": {
        "en": "BackQ, Dock and loginwindow never receive a quit request from BackQ.",
        "zh-Hans": "不会向 BackQ 自身、Dock 或 loginwindow 发送退出请求。",
        "zh-Hant": "不會向 BackQ 本身、Dock 或 loginwindow 傳送結束要求。"
    },
    "settings.approval": {
        "en": "Approve BackQ in System Settings → General → Login Items & Extensions.",
        "zh-Hans": "请在系统设置 → 通用 → 登录项与扩展中允许 BackQ。",
        "zh-Hant": "請在系統設定 → 一般 → 登入項目與延伸功能中允許 BackQ。"
    },
    "settings.loginError": {
        "en": "Could not update login items. Check that BackQ is installed in Applications.",
        "zh-Hans": "无法更新登录项，请确认已将 BackQ 安装到“应用程序”。",
        "zh-Hant": "無法更新登入項目，請確認已將 BackQ 安裝至「應用程式」。"
    },
    "about.title": {
        "en": "About BackQ",
        "zh-Hans": "关于还我快捷键",
        "zh-Hant": "關於還我快捷鍵"
    },
    "about.project": {
        "en": "BackQ on GitHub",
        "zh-Hans": "GitHub 项目主页",
        "zh-Hant": "GitHub 專案首頁"
    },
    "menu.window": {
        "en": "Window",
        "zh-Hans": "窗口",
        "zh-Hant": "視窗"
    },
    "menu.close": {
        "en": "Close Window",
        "zh-Hans": "关闭窗口",
        "zh-Hant": "關閉視窗"
    },
    "menu.minimize": {
        "en": "Minimize",
        "zh-Hans": "最小化",
        "zh-Hant": "最小化"
    },
    "menu.hide": {
        "en": "Hide BackQ",
        "zh-Hans": "隐藏 BackQ",
        "zh-Hant": "隱藏 BackQ"
    }
}


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def catalog(strings):
    return {
        "sourceLanguage": "en",
        "strings": {
            key: {
                "extractionState": "manual",
                "localizations": {lang: unit(value) for lang, value in data.items()},
            }
            for key, data in strings.items()
        },
        "version": "1.0",
    }


def main():
    problems = []
    for key, data in T.items():
        for lang, value in data.items():
            if not value.strip() or re.findall(r"%.", value) != re.findall(r"%.", data.get("en", "")):
                problems.append(f"empty text or mismatched placeholders {key} [{lang}]")
        for lang in LANGS:
            if lang not in data:
                problems.append(f"missing {key} [{lang}]")
        for lang in data:
            if lang not in LANGS:
                problems.append(f"unknown lang {key} [{lang}]")
    if problems:
        print("\n".join(problems))
        sys.exit(1)

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    loc_dir = os.path.join(root, "BackQ", "Localization")
    os.makedirs(loc_dir, exist_ok=True)

    localizable = catalog(T)
    with open(os.path.join(loc_dir, "Localizable.xcstrings"), "w", encoding="utf-8") as f:
        json.dump(localizable, f, ensure_ascii=False, indent=2)
        f.write("\n")

    info = catalog({"CFBundleDisplayName": T["app.title"]})
    with open(os.path.join(loc_dir, "InfoPlist.xcstrings"), "w", encoding="utf-8") as f:
        json.dump(info, f, ensure_ascii=False, indent=2)
        f.write("\n")

    total = sum(len(d) for d in T.values())
    print(f"OK: {len(T)} keys x {len(LANGS)} languages = {total} translated units")


if __name__ == "__main__":
    main()