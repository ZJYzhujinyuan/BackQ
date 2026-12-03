import Foundation

// Standalone check for EngineLifecycle (no Xcode test target, no accessibility
// permission required). Run via: bash Scripts/run-tests.sh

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

print("EngineLifecycle")

// 1. A fresh start is accepted.
var life = EngineLifecycle()
let firstStart = life.beginStart()
expect(life.accepts(firstStart), "running report from the current start is delivered")

// 2. A stop right after a start invalidates the start's pending report.
let stopAfterStart = life.beginStop()
expect(!life.accepts(firstStart), "late 'running' after stop is dropped")
expect(life.accepts(stopAfterStart), "'stopped' from the newest cycle is delivered")

// 3. start → stop → start: only the newest running may reach the UI.
let secondStart = life.beginStart()
let secondStop = life.beginStop()
expect(!life.accepts(secondStart), "running from the superseded start is dropped")
expect(life.accepts(secondStop), "stopped wins over a queued running")
let thirdStart = life.beginStart()
expect(life.accepts(thirdStart), "newest start still reports running")

// 4. A failure inside the same generation is delivered (fail() reports without bumping).
let failGen = life.generation
expect(life.accepts(failGen), "failure report in the live generation is delivered")

// 5. A failure from an old generation must not override a newer state.
let staleFail = failGen
_ = life.beginStop()
expect(!life.accepts(staleFail), "failure from a previous cycle is dropped")

// 6. Generation never repeats, even across many rapid toggles.
var seen = Set<Int>()
var loop = EngineLifecycle()
for index in 0..<200 {
    let gen = index.isMultiple(of: 2) ? loop.beginStart() : loop.beginStop()
    expect(seen.insert(gen).inserted, "generation \(gen) is unique (toggle \(index))")
}

print(failures == 0 ? "PASS (\(checks) checks)" : "FAILED (\(failures)/\(checks) checks)")
exit(failures == 0 ? 0 : 1)
