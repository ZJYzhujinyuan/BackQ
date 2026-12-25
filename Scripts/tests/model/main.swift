import AppKit
import Combine

@MainActor final class Spy: TapDriving {
    var onIntercept: ((NSRunningApplication) -> Void)?
    var onSelfQuitBlocked: (() -> Void)?
    var onStateChange: ((EventTapController.State) -> Void)?
    var history: [EventTapController.Config] = []
    func apply(_ config: EventTapController.Config) { history.append(config) }
    func stop() { onStateChange?(.stopped) }
}

await MainActor.run {
    var checks = 0
    func verify(_ value: Bool, _ name: String) {
        precondition(value, name)
        checks += 1
    }
    let suite = "BackQ-tests-" + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    var trusted = false
    let permission = PermissionManager(trustProvider: { trusted })
    let spy = Spy()
    let model = AppModel(defaults: prefs, permission: permission, tap: spy, quitKey: 12)
    verify(spy.history.map(\.enabled) == [false], "initial configuration only once")
    for value in [true, false, true] {
        trusted = value
        permission.refresh()
        permission.refresh()
    }
    verify(spy.history.map(\.enabled) == [false, true, false, true], "no stale trust after willSet")
    spy.onStateChange?(.running)
    verify(model.isActivelyIntercepting, "granted and running")
    model.takeoverEnabled = false
    for value in [false, true] {
        trusted = value
        permission.refresh()
        verify(spy.history.last?.enabled == false, "paused through permission changes")
    }
    model.takeoverEnabled = true
    let id = "com.tencent.xinWeChat"
    let rules = model.rules
    rules.add(id)
    verify(spy.history.last?.includes(id) == false, "exclusion immediate")
    rules.remove(id)
    verify(AppRuleStore(defaults: prefs).includedBundleIDs.contains(id), "inclusion preserved")
    rules.add(id)
    rules.mode = .list
    rules.remove(id)
    verify(AppRuleStore(defaults: prefs).excludedBundleIDs == [id], "exclusion preserved")
    rules.includedBundleIDs = []
    verify(AppRuleStore(defaults: prefs).includedBundleIDs.isEmpty, "intentionally empty list persists")
    verify(LanguageManager.supported.map(\.code) == ["en", "zh-Hans", "zh-Hant"], "three languages")
    prefs.set("ja", forKey: "appLanguage")
    verify(LanguageManager(defaults: prefs).selection == "system", "migrate removed language")
    for (pref, code) in [("zh-TW", "zh-Hant"), ("zh-HK", "zh-Hant"), ("zh-Hans-HK", "zh-Hans"), ("ja", "en")] {
        verify(LanguageManager.matchSystemLanguage([pref]) == code, "system language fallback")
    }
    verify(!model.silentLaunch, "silent mode off on clean install")
    model.silentLaunch = true
    verify(prefs.bool(forKey: "silentLaunch"), "save silent preference")
    print("PASS (\(checks) checks)")
}
