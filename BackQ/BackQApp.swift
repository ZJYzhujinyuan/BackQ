import SwiftUI
import AppKit
import Combine

enum Project {
    static let url = URL(string: "https://github.com/ZJYzhujinyuan/BackQ")!
}

/// Start as an accessory. Only create a window when requested, so a silent
/// launch cannot restore a scene or briefly put a window in front of the user.
@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static let showWindowRequest = Notification.Name("com.julian.backq.showWindow")
    private let lang = LanguageManager.shared
    private let model = AppModel()
    private var statusBar: StatusBarController?
    private var window: NSWindow?
    private var observers = Set<AnyCancellable>()
    private var prompted = false

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusBar = StatusBarController(model: model, lang: lang)
        NotificationCenter.default.publisher(for: Self.showWindowRequest)
            .sink { [weak self] _ in self?.showMainWindow() }
            .store(in: &observers)
        lang.$effectiveCode.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateMenu() }
            .store(in: &observers)
        updateMenu()
        if !model.silentLaunch { showMainWindow() }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.permission.refresh()
        model.loginItem.refresh()
        model.refreshLayout()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { model.stop() }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    @objc private func showMainWindow() {
        model.loginItem.refresh()
        model.permission.refresh()
        model.refreshLayout()
        NSApp.setActivationPolicy(.regular)
        if window == nil {
            let view = ContentView()
                .environmentObject(model)
                .environmentObject(model.rules)
                .environmentObject(model.permission)
                .environmentObject(model.loginItem)
                .environmentObject(lang)
            let main = NSWindow(contentViewController: NSHostingController(rootView: view))
            main.styleMask = [.titled, .closable, .miniaturizable]
            main.isReleasedWhenClosed = false
            main.isRestorable = false
            main.title = lang.string("app.title")
            main.setContentSize(NSSize(width: 480, height: 720))
            main.setFrameAutosaveName("BackQMain")
            if !main.setFrameUsingName("BackQMain") { main.center() }
            main.delegate = self
            window = main
        }
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
        if !prompted && !model.permission.isTrusted {
            prompted = true
            model.permission.promptSystemDialog()
        }
    }

    private func updateMenu() {
        let title = lang.string("app.title")
        window?.title = title
        let main = NSMenu()
        let appMenu = NSMenu(title: title)
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: lang.string("about.title"), action: #selector(about), keyEquivalent: "").target = self
        appMenu.addItem(withTitle: lang.string("about.project"), action: #selector(project), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: lang.string("menu.hide"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: lang.string("action.quitApp"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let windows = NSMenu(title: lang.string("menu.window"))
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = windows
        windows.addItem(withTitle: lang.string("statusbar.showWindow"), action: #selector(showMainWindow), keyEquivalent: "").target = self
        windows.addItem(withTitle: lang.string("menu.minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windows.addItem(withTitle: lang.string("menu.close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.mainMenu = main
    }

    @objc private func project() { NSWorkspace.shared.open(Project.url) }

    @objc private func about() {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let credits = NSAttributedString(string: Project.url.absoluteString, attributes: [
            .link: Project.url, .paragraphStyle: style, .font: NSFont.systemFont(ofSize: 12)
        ])
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: lang.string("app.title"), .credits: credits
        ])
    }
}
