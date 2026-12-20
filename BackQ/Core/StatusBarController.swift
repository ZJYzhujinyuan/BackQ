import AppKit
import Combine

/// Everything the menu bar item shows, collapsed into one value so identical
/// states can be compared in a single `==`.
private struct StatusBarPresentation: Equatable {
    let stateTitle: String
    let stateSymbol: String
    let showTitle: String
    let takeoverTitle: String
    let retryTitle: String
    let retryHidden: Bool
    let quitTitle: String
}

/// Optional menu bar status icon (off by default).
///
/// The item mirrors the live engine state and offers the actions that matter
/// once the Dock icon is gone: show the window, pause/resume, and quit.
/// The menu is built once and its item titles are updated in place: rebuilding
/// an open menu on every state change made it flicker and lose tracking.
@MainActor
final class StatusBarController: NSObject {
    private let model: AppModel
    private let lang: LanguageManager
    private var statusItem: NSStatusItem?
    private var menu: NSMenu?
    private var stateItem: NSMenuItem?
    private var showItem: NSMenuItem?
    private var takeoverItem: NSMenuItem?
    private var retryItem: NSMenuItem?
    private var quitItem: NSMenuItem?
    private var presented: StatusBarPresentation?
    private var cancellables = Set<AnyCancellable>()

    init(model: AppModel, lang: LanguageManager) {
        self.model = model
        self.lang = lang
        super.init()

        // Visibility follows the user setting (default off).
        model.$showStatusBar
            .removeDuplicates()
            .sink { [weak self] on in
                self?.applyVisibility(on)
            }
            .store(in: &cancellables)

        // Only the values this item actually displays: a new intercepted quits
        // counter or an appearance change must not touch the status bar.
        let signals: [AnyPublisher<Void, Never>] = [
            model.$takeoverEnabled.map { _ in () }.eraseToAnyPublisher(),
            model.$engineState.map { _ in () }.eraseToAnyPublisher(),
            model.permission.$isTrusted.map { _ in () }.eraseToAnyPublisher(),
            lang.$effectiveCode.map { _ in () }.eraseToAnyPublisher(),
        ]
        Publishers.MergeMany(signals)
            .sink { [weak self] in
                DispatchQueue.main.async { self?.refresh() }
            }
            .store(in: &cancellables)

        applyVisibility(model.showStatusBar)
    }

    // MARK: - State

    private var isEngineUnavailable: Bool {
        model.permission.isTrusted && model.takeoverEnabled && model.engineState == .unavailable
    }

    private var stateTitle: String {
        if !model.permission.isTrusted { return lang.string("status.needsPermission") }
        if isEngineUnavailable { return lang.string("status.unavailable") }
        return model.isActivelyIntercepting ? lang.string("status.active") : lang.string("status.paused")
    }

    private var stateSymbol: String {
        if !model.permission.isTrusted || isEngineUnavailable { return "exclamationmark.triangle.fill" }
        return model.isActivelyIntercepting ? "command" : "pause.circle"
    }

    private var presentation: StatusBarPresentation {
        StatusBarPresentation(
            stateTitle: stateTitle,
            stateSymbol: stateSymbol,
            showTitle: lang.string("statusbar.showWindow"),
            takeoverTitle: model.takeoverEnabled ? lang.string("action.pause") : lang.string("action.enable"),
            retryTitle: lang.string("action.retry"),
            retryHidden: !isEngineUnavailable,
            quitTitle: lang.string("action.quitApp")
        )
    }

    // MARK: - Presentation

    private func applyVisibility(_ on: Bool) {
        if on {
            guard statusItem == nil else { return refresh() }
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            statusItem = item
            item.menu = makeMenu()
            refresh()
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
            menu = nil
            stateItem = nil
            showItem = nil
            takeoverItem = nil
            retryItem = nil
            quitItem = nil
            presented = nil
        }
    }

    private func refresh() {
        guard let button = statusItem?.button else { return }
        let next = presentation
        guard next != presented else { return }
        presented = next

        let symbol = NSImage(systemSymbolName: next.stateSymbol, accessibilityDescription: next.stateTitle)
        symbol?.isTemplate = true
        button.image = symbol
        button.toolTip = next.stateTitle
        button.setAccessibilityLabel(next.stateTitle)

        stateItem?.title = next.stateTitle
        stateItem?.image = NSImage(systemSymbolName: next.stateSymbol, accessibilityDescription: nil)
        showItem?.title = next.showTitle
        takeoverItem?.title = next.takeoverTitle
        retryItem?.title = next.retryTitle
        retryItem?.isHidden = next.retryHidden
        quitItem?.title = next.quitTitle
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        // Live state, non-interactive.
        let state = NSMenuItem(title: stateTitle, action: nil, keyEquivalent: "")
        state.image = NSImage(systemSymbolName: stateSymbol, accessibilityDescription: nil)
        state.isEnabled = false
        stateItem = state
        menu.addItem(state)
        menu.addItem(.separator())

        let retry = action(lang.string("action.retry"), #selector(retryEngine))
        retry.isHidden = !isEngineUnavailable
        retryItem = retry
        menu.addItem(retry)

        let show = action(lang.string("statusbar.showWindow"), #selector(showWindow))
        showItem = show
        menu.addItem(show)

        let takeover = action(
            model.takeoverEnabled ? lang.string("action.pause") : lang.string("action.enable"),
            #selector(toggleTakeover)
        )
        takeoverItem = takeover
        menu.addItem(takeover)

        menu.addItem(.separator())

        let quit = action(lang.string("action.quitApp"), #selector(quitApp))
        quitItem = quit
        menu.addItem(quit)

        self.menu = menu
        return menu
    }

    private func action(_ title: String, _ selector: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        item.target = self
        item.isEnabled = true
        return item
    }

    // MARK: - Actions

    @objc private func showWindow() {
        // Decoupled through a notification: SwiftUI's delegate adaptor is not
        // guaranteed to be our AppDelegate, and menu tracking delays AppKit calls.
        NotificationCenter.default.post(name: AppDelegate.showWindowRequest, object: nil)
    }

    @objc private func toggleTakeover() {
        model.takeoverEnabled.toggle()
    }

    @objc private func retryEngine() {
        model.retryEngine()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
