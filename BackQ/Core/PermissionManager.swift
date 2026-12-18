import AppKit
import ApplicationServices

/// Tracks the Accessibility (TCC) permission required by an active CGEventTap.
/// BackQ never requests anything beyond this single permission.
@MainActor
final class PermissionManager: ObservableObject {
    /// Only written when the answer actually changed, so a 1 Hz probe cannot
    /// re-render the whole window every second.
    @Published private(set) var isTrusted: Bool
    private var timer: Timer?
    private var observesSystemChanges = false
    /// Injectable so the deduplication logic can be tested without touching TCC.
    private let trustProvider: () -> Bool

    init(trustProvider: @escaping () -> Bool = { AXIsProcessTrusted() }) {
        self.trustProvider = trustProvider
        isTrusted = trustProvider()
    }

    /// True while the 1 Hz probe is still running (i.e. permission not granted).
    var isPolling: Bool { timer != nil }

    func refresh() {
        let now = trustProvider()
        guard now != isTrusted else { return }
        isTrusted = now
        // Once granted, polling has done its job: keep watching through the
        // system notifications, and start polling again only if it is revoked.
        if now {
            stopTimer()
        } else {
            startTimer()
        }
    }

    /// Installs the system observers and starts the 1 Hz probe only when the
    /// permission is still missing. Launching with the grant already in place is
    /// the common case, and must not leave a timer running forever.
    func startPolling() {
        installObservers()
        if !isTrusted {
            startTimer()
        }
    }

    private func startTimer() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func installObservers() {
        guard !observesSystemChanges else { return }
        observesSystemChanges = true

        // macOS caches the trust answer per process; the system broadcasts this
        // notification when Accessibility grants change. Refresh immediately so
        // the user never needs to relaunch after granting permission.
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    /// Shows the system accessibility prompt (once per app identity).
    func promptSystemDialog() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
