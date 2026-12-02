import AppKit
import Combine
import os

/// Central coordinator: wires permission state, user rules and the event tap,
/// and performs standard quits. All state lives in memory or local UserDefaults.
@MainActor
final class AppModel: ObservableObject {
    enum EngineState: Equatable {
        case stopped
        case running
        case unavailable
    }

    struct QuitEvent: Identifiable {
        let id = UUID()
        let date: Date
        let appName: String
        let bundleID: String
        let success: Bool
    }

    @Published var takeoverEnabled: Bool {
        didSet {
            defaults.set(takeoverEnabled, forKey: "takeoverEnabled")
            reconfigure()
        }
    }
    @Published private(set) var engineState: EngineState = .stopped
    @Published private(set) var sessionCount: Int = 0
    @Published private(set) var recentEvents: [QuitEvent] = []

    let permission = PermissionManager()
    let rules = AppRuleStore()
    let loginItem = LoginItemManager()

    private let tap = EventTapController()
    private let defaults = UserDefaults.standard
    private let logger = Logger(subsystem: "com.julian.backq", category: "engine")
    private var cancellables = Set<AnyCancellable>()

    /// Never intercept ourselves or core system processes.
    static let protectedBundleIDs: Set<String> = [
        Bundle.main.bundleIdentifier ?? "com.julian.backq",
        "com.apple.loginwindow",
        "com.apple.dock",
    ]

    init() {
        takeoverEnabled = defaults.object(forKey: "takeoverEnabled") as? Bool ?? true

        tap.onIntercept = { [weak self] pid in
            DispatchQueue.main.async {
                self?.performQuit(pid: pid)
            }
        }
        tap.onStateChange = { [weak self] state in
            guard let self else { return }
            switch state {
            case .running: self.engineState = .running
            case .stopped: self.engineState = .stopped
            case .failed: self.engineState = .unavailable
            }
            self.logger.info("engine state: \(String(describing: state), privacy: .public)")
        }

        permission.$isTrusted
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.reconfigure()
            }
            .store(in: &cancellables)

        rules.objectWillChange
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.reconfigure()
                }
            }
            .store(in: &cancellables)

        permission.startPolling()
        if !permission.isTrusted {
            permission.promptSystemDialog()
        }
        reconfigure()
        logger.info("BackQ launched, accessibility trusted=\(self.permission.isTrusted)")
    }

    var isActivelyIntercepting: Bool {
        takeoverEnabled && permission.isTrusted && engineState == .running
    }

    private func reconfigure() {
        var config = EventTapController.Config()
        config.enabled = takeoverEnabled && permission.isTrusted
        config.mode = rules.mode == .global ? .global : .list
        config.bundleIDs = rules.activeBundleIDs
        config.protectedBundleIDs = Self.protectedBundleIDs
        tap.updateConfig(config)
        if config.enabled {
            tap.start()
        } else {
            tap.stop()
        }
    }

    /// Standard quit only — the target app keeps its own save/confirm dialogs.
    /// forceTerminate is intentionally never used.
    private func performQuit(pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else { return }
        let name = app.localizedName ?? app.bundleIdentifier ?? "Unknown"
        let success = app.terminate()
        sessionCount += 1
        recentEvents.insert(
            QuitEvent(date: Date(), appName: name, bundleID: app.bundleIdentifier ?? "", success: success),
            at: 0
        )
        if recentEvents.count > 30 {
            recentEvents.removeLast(recentEvents.count - 30)
        }
        logger.info("intercepted ⌘Q → \(name, privacy: .public), terminate=\(success)")
    }
}