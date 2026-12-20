import AppKit
import Combine
import os

/// Central coordinator: wires permission state, user rules and the event tap,
/// and performs standard quits. All state lives in memory or local UserDefaults.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case dark, light, system

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .dark: "settings.dark"
        case .light: "settings.light"
        case .system: "settings.auto"
        }
    }
}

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
    /// Optional menu bar status icon. Off by default — BackQ stays invisible.
    @Published var showStatusBar: Bool {
        didSet {
            defaults.set(showStatusBar, forKey: "showStatusBar")
        }
    }
    /// Optional guard: ⌘Q never quits BackQ. Off by default.
    @Published var quitGuardEnabled: Bool {
        didSet {
            defaults.set(quitGuardEnabled, forKey: "quitGuardEnabled")
            reconfigure()
        }
    }
    /// Silent launch: when system starts BackQ as a login item, stay in the
    /// background without showing the window. Off by default; a manual launch
    /// still shows the window normally.
    @Published var silentLaunch: Bool {
        didSet {
            defaults.set(silentLaunch, forKey: "silentLaunch")
        }
    }
    /// Appearance chosen from a menu: dark, light, or follow the system.
    /// Defaults to light so a fresh install keeps the restrained look.
    @Published var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: "appearanceMode")
            applyAppearance()
        }
    }
    @Published private(set) var engineState: EngineState = .stopped
    @Published private(set) var sessionCount: Int = 0
    @Published private(set) var recentEvents: [QuitEvent] = []

    let permission = PermissionManager()
    let rules = AppRuleStore()
    let loginItem = LoginItemManager()

    /// Shared instance so the AppDelegate (window/status-bar plumbing) and the
    /// SwiftUI scene operate on the same model.
    static let shared = AppModel()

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
        showStatusBar = defaults.object(forKey: "showStatusBar") as? Bool ?? false
        quitGuardEnabled = defaults.object(forKey: "quitGuardEnabled") as? Bool ?? false
        silentLaunch = defaults.object(forKey: "silentLaunch") as? Bool ?? false
        if let raw = defaults.string(forKey: "appearanceMode"),
           let mode = AppearanceMode(rawValue: raw) {
            appearanceMode = mode
        } else if defaults.bool(forKey: "appearanceAuto") {
            appearanceMode = .system
        } else if defaults.bool(forKey: "appearanceDark") {
            appearanceMode = .dark
        } else {
            appearanceMode = .light
        }

        tap.onIntercept = { [weak self] pid, bundleID in
            DispatchQueue.main.async {
                self?.performQuit(pid: pid, expectedBundleID: bundleID)
            }
        }
        tap.onSelfQuitBlocked = { [weak self] in
            DispatchQueue.main.async {
                // Audible feedback: the key was recognized but deliberately ignored.
                NSSound.beep()
                self?.logger.info("blocked ⌘Q for BackQ itself (quit guard on)")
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
        applyAppearance()
        logger.info("BackQ launched, accessibility trusted=\(self.permission.isTrusted)")
    }

    /// Drives the whole app (window chrome, popovers, menu bar item menus).
    func applyAppearance() {
        let resolved: NSAppearance?
        switch appearanceMode {
        case .system: resolved = nil
        case .light: resolved = NSAppearance(named: .aqua)
        case .dark: resolved = NSAppearance(named: .darkAqua)
        }
        DispatchQueue.main.async {
            NSApp.appearance = resolved
        }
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
        config.selfBundleID = Bundle.main.bundleIdentifier ?? "com.julian.backq"
        config.blockSelfQuit = quitGuardEnabled
        tap.updateConfig(config)
        if config.enabled {
            tap.start()
        } else {
            tap.stop()
        }
    }

    /// Retry starting the event tap after the engine reported itself unavailable.
    /// EventTapController clears its tap state on failure, so a fresh start is safe.
    func retryEngine() {
        reconfigure()
    }

    /// Standard quit only — the target app keeps its own save/confirm dialogs.
    /// forceTerminate is intentionally never used.
    private func performQuit(pid: pid_t, expectedBundleID: String) {
        // `terminate()` is asynchronous, so the pid may already have been reused
        // by another app between the key press and this call. Never quit a
        // process that is no longer the one the user aimed at.
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else { return }
        guard app.bundleIdentifier == expectedBundleID else {
            logger.error("skipped quit: pid \(pid) no longer belongs to \(expectedBundleID, privacy: .public)")
            return
        }

        let name = app.localizedName ?? expectedBundleID
        let success = app.terminate()
        if success {
            // The counter means "apps actually asked to quit", not "keys pressed".
            sessionCount += 1
        }
        recentEvents.insert(
            QuitEvent(date: Date(), appName: name, bundleID: expectedBundleID, success: success),
            at: 0
        )
        if recentEvents.count > 30 {
            recentEvents.removeLast(recentEvents.count - 30)
        }
        logger.info("intercepted ⌘Q → \(name, privacy: .public), terminate=\(success)")
    }
}