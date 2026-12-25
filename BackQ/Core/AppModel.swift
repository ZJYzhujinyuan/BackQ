import AppKit
import Combine
import Carbon.HIToolbox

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
    /// Hide the window on cold launch only. Reopening always shows settings.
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

    let permission: PermissionManager
    let rules: AppRuleStore
    let loginItem = LoginItemManager()
    private let tap: TapDriving
    private let defaults: UserDefaults
    private var quitKey: Int64?
    private var observers = Set<AnyCancellable>()

    /// Never intercept ourselves or core system processes.
    static let protectedBundleIDs: Set<String> = [
        Bundle.main.bundleIdentifier ?? "com.julian.backq",
        "com.apple.loginwindow",
        "com.apple.dock",
    ]

    convenience init() {
        self.init(defaults: .standard, permission: PermissionManager(),
                  tap: EventTapController(), quitKey: QuitKey.current())
        permission.startPolling()
        observeSystemChanges()
        applyAppearance()
    }

    init(defaults: UserDefaults, permission: PermissionManager, tap: TapDriving, quitKey: Int64?) {
        self.defaults = defaults
        self.permission = permission
        self.tap = tap
        self.quitKey = quitKey
        rules = AppRuleStore(defaults: defaults)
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

        tap.onIntercept = { [weak self] app in self?.performQuit(app) }
        tap.onSelfQuitBlocked = { NSSound.beep() }
        tap.onStateChange = { [weak self] state in
            switch state {
            case .running: self?.engineState = .running
            case .stopped: self?.engineState = .stopped
            case .failed: self?.engineState = .unavailable
            }
        }
        // @Published delivers during willSet. Reading isTrusted here would use the old value.
        permission.$isTrusted.removeDuplicates().sink { [weak self] trusted in
            self?.reconfigure(trusted: trusted)
        }.store(in: &observers)
        rules.onChange = { [weak self] in self?.reconfigure() }
    }

    private func observeSystemChanges() {
        DistributedNotificationCenter.default().publisher(
            for: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        ).receive(on: DispatchQueue.main).sink { [weak self] _ in
            self?.refreshLayout()
        }.store(in: &observers)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: DispatchQueue.main).sink { [weak self] _ in
                self?.retryEngine()
            }.store(in: &observers)
    }

    func refreshLayout() {
        let key = QuitKey.current()
        guard key != quitKey else { return }
        quitKey = key
        reconfigure()
    }

    func stop() { tap.stop() }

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

    private func configuration(trusted: Bool) -> EventTapController.Config {
        var config = EventTapController.Config()
        config.enabled = takeoverEnabled && trusted
        config.quitKey = quitKey
        config.mode = rules.mode == .global ? .global : .list
        config.bundleIDs = rules.activeBundleIDs
        config.protectedBundleIDs = Self.protectedBundleIDs
        config.selfBundleID = Bundle.main.bundleIdentifier ?? "com.julian.backq"
        config.blockSelfQuit = quitGuardEnabled
        return config
    }

    private func reconfigure(trusted: Bool? = nil) {
        tap.apply(configuration(trusted: trusted ?? permission.isTrusted))
    }

    func retryEngine() {
        permission.refresh()
        quitKey = QuitKey.current()
        tap.stop()
        reconfigure()
    }

    /// Keep the original running application, not just its PID. A reused PID
    /// (including another launch of the same bundle) must not become a target.
    private func performQuit(_ original: NSRunningApplication) {
        guard takeoverEnabled, permission.isTrusted, !original.isTerminated,
              let expectedBundleID = original.bundleIdentifier,
              configuration(trusted: true).includes(expectedBundleID),
              let app = NSRunningApplication(processIdentifier: original.processIdentifier),
              !app.isTerminated, app.isEqual(original),
              app.bundleIdentifier == expectedBundleID, app.launchDate == original.launchDate
        else { return }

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
    }
}
