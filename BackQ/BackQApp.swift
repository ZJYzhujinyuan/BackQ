import SwiftUI
import AppKit
import CoreServices

/// Window + presence plumbing for 0.2:
/// - closing the window keeps it alive but hidden, so the process (and the ⌘Q
///   tap) keeps running and reopening is instant;
/// - the Dock icon disappears while the window is closed, so BackQ leaves no
///   permanent presence unless the user turns the menu bar icon on;
/// - BackQ answers reopen itself instead of letting SwiftUI build a duplicate
///   window; the menu bar icon posts the same request.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBar: StatusBarController?
    private var closeProxies: [ObjectIdentifier: HideOnCloseProxy] = [:]
    /// Set while terminating so the close veto cannot block quitting.
    private var isTerminating = false
    /// While true, automatic window presentation is suppressed (silent launch
    /// after being started at login). Cleared as soon as the user asks for the
    /// window, e.g. by reopening the app or using the menu bar item.
    private var suppressAutomaticWindow = false

    static let showWindowRequest = Notification.Name("com.julian.backq.showWindow")

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        isTerminating = true
        return .terminateNow
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 静默启动：开机自启后不显示窗口。仅在系统以登录项拉起且设置开启时生效；
        // 手动打开应用（没有登录项启动标记）始终正常显示窗口。
        suppressAutomaticWindow = AppModel.shared.silentLaunch && Self.launchedAsLoginItem()
        if suppressAutomaticWindow {
            NSApp.setActivationPolicy(.accessory)
        } else {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }

        statusBar = StatusBarController(model: AppModel.shared, lang: LanguageManager.shared)

        DispatchQueue.main.async { [weak self] in
            self?.installCloseProxy()
            self?.hideMainWindowIfSuppressing()
        }
        // SwiftUI may create/order its scene window slightly after didFinishLaunching.
        if suppressAutomaticWindow {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.hideMainWindowIfSuppressing()
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.installCloseProxy()
                self?.hideMainWindowIfSuppressing()
            }
        }

        NotificationCenter.default.addObserver(
            forName: Self.showWindowRequest,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showMainWindow()
        }
    }

    /// We handle reopen ourselves: bringing back the preserved window and
    /// returning false keeps SwiftUI from creating a second WindowGroup window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return false
    }

    func showMainWindow() {
        suppressAutomaticWindow = false
        NSApp.setActivationPolicy(.regular)
        guard let window = mainWindow else { return }
        installCloseProxy(for: window)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Keeps the main window hidden while the process was started silently at
    /// login. SwiftUI may try to present its scene window on launch, so this is
    /// called after launch and whenever a window becomes key until the user
    /// explicitly reopens the app.
    private func hideMainWindowIfSuppressing() {
        guard suppressAutomaticWindow, let window = mainWindow else { return }
        installCloseProxy(for: window)
        window.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    /// True when LaunchServices started this process as a login item
    /// (`SMAppService.mainApp`): macOS marks the open-application AppleEvent
    /// with `keyAELaunchedAsLogInItem` inside `keyAEPropData`.
    private static func launchedAsLoginItem() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication),
              let propData = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData)),
              propData.enumCodeValue == OSType(keyAELaunchedAsLogInItem) else {
            return false
        }
        return true
    }

    /// Single scene window: match SwiftUI's scene identifier instead of taking
    /// whatever happens to be first in `NSApp.windows` (panels, sheets, dialogs).
    private var mainWindow: NSWindow? {
        let sceneWindows = NSApp.windows.filter { window in
            guard !(window is NSPanel) else { return false }
            let id = window.identifier?.rawValue ?? ""
            // SwiftUI 6 tags a `Window(id:)` scene window as "main"; older
            // WindowGroup windows carried "...AppWindow-1". Accept both.
            return id == "main" || id.contains("AppWindow") || id.hasPrefix("main-")
        }
        if let main = sceneWindows.first(where: { $0.isMainWindow }) ?? sceneWindows.first {
            return main
        }
        return NSApp.windows.first {
            !($0 is NSPanel) && $0.canBecomeMain && $0.isVisible
        }
    }

    private func hide(window: NSWindow) {
        window.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    /// Intercepts every close path (red traffic light, ⌘W, AppleScript close)
    /// at the delegate level. SwiftUI's own delegate keeps receiving all other
    /// callbacks through this thin proxy.
    private func installCloseProxy(for window: NSWindow) {
        guard let original = window.delegate else { return }

        let key = ObjectIdentifier(window)
        if let existing = closeProxies[key], window.delegate === existing { return }

        let proxy = HideOnCloseProxy(original: original) { [weak self] closingWindow in
            guard let self else { return true }
            if self.isTerminating { return true }
            self.hide(window: closingWindow)
            return false
        }
        closeProxies[key] = proxy
        window.delegate = proxy
    }

    private func installCloseProxy() {
        guard let window = mainWindow else { return }
        installCloseProxy(for: window)
    }
}

/// Forwards everything to SwiftUI's window delegate, except ordinary closing,
/// which we turn into hiding.
private final class HideOnCloseProxy: NSObject, NSWindowDelegate {
    /// Held strongly on purpose: `NSWindow.delegate` is already a weak
    /// reference, so storing the original weakly here made a double-weak
    /// chain. SwiftUI's delegate could be released at any time and every
    /// forwarded callback would silently stop reaching it.
    private let original: NSWindowDelegate
    private let onShouldClose: (NSWindow) -> Bool

    init(original: NSWindowDelegate, onShouldClose: @escaping (NSWindow) -> Bool) {
        self.original = original
        self.onShouldClose = onShouldClose
        super.init()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        onShouldClose(sender)
    }

    override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) { return true }
        return original.responds(to: aSelector)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        original
    }
}

@main
struct BackQApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel.shared
    @StateObject private var lang = LanguageManager.shared

    var body: some Scene {
        // Single-instance scene: no ⌘N, no second window that would fight the
        // preserved one for "the main window".
        Window(lang.string("app.title"), id: "main") {
            ContentView()
                .environmentObject(model)
                .environmentObject(model.rules)
                .environmentObject(model.permission)
                .environmentObject(model.loginItem)
                .environmentObject(lang)
                .environment(\.locale, lang.locale)
                .environment(\.layoutDirection, lang.layoutDirection)
                .navigationTitle(lang.string("app.title"))
        }
        .windowResizability(.contentSize)
    }
}
