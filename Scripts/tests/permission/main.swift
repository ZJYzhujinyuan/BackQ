import AppKit
import Combine
import Foundation

// PermissionManager dedupe check: no accessibility permission needed because the
// trust probe is injected.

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

await MainActor.run {
    print("PermissionManager")

    var trusted = false
    let manager = PermissionManager(trustProvider: { trusted })

    var emissions = 0
    let subscription = manager.$isTrusted.sink { _ in emissions += 1 }
    expect(emissions == 1, "new subscriber receives the current value once")

    manager.startPolling()
    expect(manager.isPolling, "polling starts while permission is missing")

    for _ in 0..<10 { manager.refresh() }
    expect(emissions == 1, "repeated identical probes publish nothing (no redraw)")

    trusted = true
    manager.refresh()
    expect(emissions == 2, "a real change publishes exactly once")
    expect(!manager.isPolling, "polling stops as soon as permission is granted")

    manager.refresh()
    expect(emissions == 2, "no further publishes while the grant is stable")

    trusted = false
    manager.refresh()
    expect(emissions == 3, "revocation publishes once")
    expect(manager.isPolling, "polling resumes after revocation")

    subscription.cancel()

    // Launching on a machine where the grant already exists is the common case:
    // no 1 Hz timer may be left running in that state.
    let alreadyTrusted = PermissionManager(trustProvider: { true })
    alreadyTrusted.startPolling()
    expect(alreadyTrusted.isTrusted, "already-granted launch reports trusted")
    expect(!alreadyTrusted.isPolling, "no poll timer starts when permission is already granted")
}

print(failures == 0 ? "PASS (\(checks) checks)" : "FAILED (\(failures)/\(checks) checks)")
exit(failures == 0 ? 0 : 1)
