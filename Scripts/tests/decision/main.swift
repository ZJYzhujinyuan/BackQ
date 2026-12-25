import Foundation
import CoreGraphics
import Carbon.HIToolbox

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
    config.quitKey = 12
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
             isRepeat: Bool = false) -> QuitDecisionEngine.Verdict {
    var flags: CGEventFlags = []
    if command { flags.insert(.maskCommand) }
    if shift { flags.insert(.maskShift) }
    if option { flags.insert(.maskAlternate) }
    if control { flags.insert(.maskControl) }
    return engine.decide(keycode: keycode, flags: flags, isRepeat: isRepeat,
                         config: config, target: { target })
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
    expect(verdict(&engine, config: config) == .intercept, "in-scope first press intercepts")
    expect(verdict(&engine, config: config, isRepeat: true) == .swallow, "in-scope repeat swallowed")
    expect(verdict(&engine, config: config, isRepeat: true) == .swallow,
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

// 7. A new physical press owns its entire repeat sequence, with no timeout.
do {
    var e = QuitDecisionEngine()
    let cfg = baseConfig(bundleIDs: ["B"])
    expect(verdict(&e, config: cfg, target: "A") == .intercept, "A starts a press")
    let held = (0..<100).map { _ in verdict(&e, config: cfg, target: "B", isRepeat: true) }
    expect(held.allSatisfy { $0 == .swallow }, "long hold never leaks to B")
    e.release(12)
    expect(verdict(&e, config: cfg, target: "B") == .passThrough, "new B press is independent")
    expect(verdict(&e, config: cfg, target: "B", isRepeat: true) == .passThrough, "all B repeats pass")
    expect(verdict(&e, config: cfg, target: "A") == .intercept, "A starts again")
    expect(verdict(&e, config: cfg, target: "B") == .passThrough, "new B press recovers a lost keyUp")
    expect(verdict(&e, config: cfg, target: "B", isRepeat: true) == .passThrough, "no stale swallow")
    expect(verdict(&e, config: cfg, target: "A") == .intercept, "fresh press works")
    expect(verdict(&e, config: cfg, target: "C") == .intercept, "next fresh press works immediately")
}

// 8. Resolution is lazy and a stale PID never falls back to another process.
do {
    var e = QuitDecisionEngine()
    let cfg = baseConfig()
    var lookups = 0
    for _ in 0..<1000 {
        _ = e.decide(keycode: 0, flags: [], isRepeat: false, config: cfg) { lookups += 1; return "A" }
    }
    let fn = e.decide(keycode: 12, flags: [.maskCommand, .maskSecondaryFn],
                      isRepeat: false, config: cfg) { lookups += 1; return "A" }
    expect(fn == .passThrough && lookups == 0, "ordinary keys and Fn+Command+Q never query apps")
    expect(e.decide(keycode: 12, flags: [.maskCommand, .maskAlphaShift],
                    isRepeat: false, config: cfg) { "A" } == .intercept, "Caps Lock does not change shortcuts")
    for id: Int64 in [1, -1, Int64.max, Int64.min] {
        let target = QuitTarget.resolve(id, lookup: { _ in nil }, front: { "B" })
        expect(target == nil, "invalid or unresolved pid cannot retarget B")
    }
    expect(QuitTarget.resolve(0, lookup: { _ in "A" }, front: { "B" }) == "B", "missing PID only")
    expect(QuitTarget.resolve(1, lookup: { _ in "A" }, front: { "B" }) == "A", "explicit PID wins")
}

// 9. Exercise the actual macOS layout tables without changing the active input source.
for (suffix, expected) in [("US", 12), ("ABC", 12), ("French", 0), ("Dvorak", 7), ("DVORAK-QWERTYCMD", 12)] {
    let filter = [kTISPropertyInputSourceID as String: "com.apple.keylayout." + suffix] as CFDictionary
    let choices = TISCreateInputSourceList(filter, true).takeRetainedValue() as! [TISInputSource]
    var cfg = baseConfig()
    cfg.quitKey = choices.first.flatMap { QuitKey.resolve($0, keyboardType: 40) }
    expect(cfg.quitKey == Int64(expected), "Command Q mapping: " + suffix)
    var e = QuitDecisionEngine()
    expect(verdict(&e, config: cfg, keycode: Int64(expected)) == .intercept, "layout-specific Q works")
    if expected != 12 {
        expect(verdict(&e, config: cfg, keycode: 12) == .passThrough, "physical ANSI Q passes in " + suffix)
    }
}
var unknown = baseConfig()
unknown.quitKey = nil
var engine = QuitDecisionEngine()
expect(verdict(&engine, config: unknown) == .passThrough, "unknown layout is never guessed")
print(failures == 0 ? "PASS (\(checks) checks)" : "FAILED (\(failures)/\(checks) checks)")
exit(failures == 0 ? 0 : 1)
