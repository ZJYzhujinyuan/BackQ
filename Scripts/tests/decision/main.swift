import Foundation

// Pure ⌘Q decision matrix checks (no accessibility permission required).
// Run via: bash Scripts/run-tests.sh

var failures = 0
var checks = 0

func expect(_ condition: Bool, _ label: String) {
    checks += 1
    if condition {
        print("  ok   \(label)")
    } else {
        failures += 1
        print("  FAIL \(label)")
    }
}

func baseConfig(mode: EventTapController.Mode = .global,
                bundleIDs: Set<String> = [],
                protected: Set<String> = ["com.apple.loginwindow", "com.apple.dock"],
                selfBundleID: String = "com.julian.backq",
                blockSelfQuit: Bool = false,
                enabled: Bool = true) -> EventTapController.Config {
    var config = EventTapController.Config()
    config.enabled = enabled
    config.mode = mode
    config.bundleIDs = bundleIDs
    config.protectedBundleIDs = protected
    config.selfBundleID = selfBundleID
    config.blockSelfQuit = blockSelfQuit
    return config
}

func verdict(_ engine: inout QuitDecisionEngine,
             config: EventTapController.Config,
             keycode: Int64 = 12,
             command: Bool = true,
             shift: Bool = false,
             option: Bool = false,
             control: Bool = false,
             target: String? = "com.example.app",
             isRepeat: Bool = false,
             now: Double = 1000) -> QuitDecisionEngine.Verdict {
    engine.decide(
        keycode: keycode,
        command: command,
        shift: shift,
        option: option,
        control: control,
        isRepeat: isRepeat,
        targetBundleID: target,
        config: config,
        now: now
    )
}

print("QuitDecisionEngine")

// 1. Exact key combination only.
do {
    let config = baseConfig()
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config) == .intercept, "⌘Q intercepts")
    expect(verdict(&engine, config: config, shift: true) == .passThrough, "⌘⇧Q passes through")
    expect(verdict(&engine, config: config, option: true) == .passThrough, "⌘⌥Q passes through")
    expect(verdict(&engine, config: config, control: true) == .passThrough, "⌘⌃Q passes through")
    expect(verdict(&engine, config: config, command: false) == .passThrough, "plain Q passes through")
    expect(verdict(&engine, config: config, keycode: 13) == .passThrough, "⌘W (keycode 13) passes through")
}

// 2. Disabled engine / missing target / protected apps.
do {
    let disabled = baseConfig(enabled: false)
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: disabled) == .passThrough, "disabled engine passes through")

    let config = baseConfig()
    expect(verdict(&engine, config: config, target: nil) == .passThrough, "missing target passes through")
    expect(verdict(&engine, config: config, target: "com.apple.dock") == .passThrough, "protected app passes through")
    expect(verdict(&engine, config: config, target: "com.apple.dock", isRepeat: true) == .passThrough,
           "protected app repeat passes through")
    expect(verdict(&engine, config: config, target: "com.apple.loginwindow") == .passThrough,
           "loginwindow passes through")
}

// 3. Global mode: excluded app keeps its full held-key stream.
do {
    let config = baseConfig(mode: .global, bundleIDs: ["com.tencent.xinWeChat"])
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config, target: "com.tencent.xinWeChat") == .passThrough,
           "global excluded app first press passes")
    expect(verdict(&engine, config: config, target: "com.tencent.xinWeChat", isRepeat: true) == .passThrough,
           "global excluded app repeat passes")
    expect(verdict(&engine, config: config, target: "com.example.other") == .intercept,
           "global non-excluded app intercepts")
}

// 4. List mode: only listed apps are intercepted.
do {
    let config = baseConfig(mode: .list, bundleIDs: ["com.tencent.xinWeChat"])
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config, target: "com.example.other") == .passThrough,
           "list unlisted app first press passes")
    expect(verdict(&engine, config: config, target: "com.example.other", isRepeat: true) == .passThrough,
           "list unlisted app repeat passes")
    expect(verdict(&engine, config: config, target: "com.tencent.xinWeChat") == .intercept,
           "list listed app intercepts")
    expect(verdict(&engine, config: config, target: "com.tencent.xinWeChat", isRepeat: true) == .swallow,
           "list listed app repeat is swallowed")
}

// 5. In-scope long press: first press intercepts, later repeats are swallowed.
do {
    let config = baseConfig()
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config, now: 100) == .intercept, "in-scope first press intercepts")
    expect(verdict(&engine, config: config, isRepeat: true, now: 100.2) == .swallow, "in-scope repeat swallowed")
    expect(verdict(&engine, config: config, isRepeat: true, now: 105) == .swallow,
           "in-scope repeat is swallowed even long after the intercept")
}

// 6. BackQ itself honours the quit guard.
do {
    let off = baseConfig()
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: off, target: "com.julian.backq") == .passThrough,
           "self ⌘Q passes when guard is off")
    expect(verdict(&engine, config: off, target: "com.julian.backq", isRepeat: true) == .passThrough,
           "self repeat passes when guard is off")

    let on = baseConfig(blockSelfQuit: true)
    var guarded = QuitDecisionEngine()
    expect(verdict(&guarded, config: on, target: "com.julian.backq") == .blockSelfQuit,
           "self first press is blocked with beep when guard is on")
    expect(verdict(&guarded, config: on, target: "com.julian.backq", isRepeat: true) == .swallow,
           "self repeat is swallowed silently when guard is on")
}

// 7. Post-intercept protection against a repeat landing on a newly frontmost,
//    out-of-scope app.
do {
    let config = baseConfig(mode: .global, bundleIDs: ["com.example.next"])
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config, target: "com.example.quit", now: 100) == .intercept,
           "first app intercepts before frontmost changes")
    expect(verdict(&engine, config: config, target: "com.example.next", isRepeat: true, now: 100.5) == .swallow,
           "out-of-scope repeat within 1s of intercept is swallowed")
    expect(verdict(&engine, config: config, target: "com.example.next", isRepeat: true, now: 100.99) == .swallow,
           "out-of-scope repeat just inside 1s window is swallowed")
    expect(verdict(&engine, config: config, target: "com.example.next", isRepeat: true, now: 101.0) == .passThrough,
           "out-of-scope repeat at 1s is passed through")
    expect(verdict(&engine, config: config, target: "com.example.next", isRepeat: false, now: 100.5) == .passThrough,
           "non-repeat on out-of-scope app is never swallowed")
}

// 8. Only real intercepts arm the repeat window; presses that pass through do not.
do {
    let config = baseConfig(mode: .global, bundleIDs: ["com.example.next"])
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config, target: "com.example.quit", now: 100) == .intercept,
           "intercept arms the repeat window")
    expect(verdict(&engine, config: config, shift: true, target: "com.example.other", now: 100.5) == .passThrough,
           "⌘⇧Q passes through during the window")
    expect(verdict(&engine, config: config, target: "com.example.next", isRepeat: true, now: 100.75) == .swallow,
           "window is still measured from the last real intercept")
    expect(verdict(&engine, config: config, target: "com.example.other", now: 101.2) == .intercept,
           "new in-scope press after the window intercepts again")
}

// 9. Another in-scope app can still be quit immediately (not a repeat).
do {
    let config = baseConfig(mode: .global)
    var engine = QuitDecisionEngine()
    expect(verdict(&engine, config: config, target: "com.example.a", now: 200) == .intercept,
           "first app intercepts")
    expect(verdict(&engine, config: config, target: "com.example.a", isRepeat: true, now: 200.1) == .swallow,
           "its repeat is swallowed")
    expect(verdict(&engine, config: config, target: "com.example.b", now: 200.2) == .intercept,
           "fresh press on another in-scope app intercepts")
}

print(failures == 0 ? "PASS (\(checks) checks)" : "FAILED (\(failures)/\(checks) checks)")
exit(failures == 0 ? 0 : 1)