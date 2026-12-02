import AppKit
import Combine

/// Optional menu bar status icon (off by default).
///
/// The item mirrors the live engine state and offers the actions that matter
/// once the Dock icon is gone: show the window, pause/resume, and quit.
/// It owns no state of its own — everything is read from `AppModel` and
/// `LanguageManager`, and rebuilt whenever either changes.
@MainActor
final class StatusBarController: NSObject {
    private let model: AppModel
    private let lang: LanguageManager
    private var statusItem: NSStatusItem?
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

        // Any state / permission / language change rebuilds the icon and menu.
        let signals: [AnyPublisher<Void, Never>] = [
            model.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            model.permission.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            lang.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
        ]
        Publishers.MergeMany(signals)
            .sink { [weak self] in
                DispatchQueue.main.async { self?.refresh() }
            }
            .store(in: &cancellables)

        applyVisibility(model.showStatusBar)
    }

    // MARK: - State

    private var stateTitle: String {
        if !model.permission.isTrusted { return lang.string("status.needsPermission") }
        return model.isActivelyIntercepting ? lang.string("status.active") : lang.string("status.paused")
    }

    private var stateSymbol: String {
        if !model.permission.isTrusted { return "exclamationmark.triangle.fill" }
        return model.isActivelyIntercepting ? "command" : "pause.circle"
    }

    // MARK: - Presentation

    private func applyVisibility(_ on: Bool) {
        if on {
            guard statusItem == nil else { return refresh() }
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            statusItem = item
            refresh()
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func refresh() {
        guard let button = statusItem?.button else { return }

        let symbol = NSImage(systemSymbolName: stateSymbol, accessibilityDescription: stateTitle)
        symbol?.isTemplate = true
        button.image = symbol
        button.toolTip = stateTitle
        button.setAccessibilityLabel(stateTitle)
        statusItem?.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        // Live state, non-interactive.
        let state = NSMenuItem(title: stateTitle, action: nil, keyEquivalent: "")
        state.image = NSImage(systemSymbolName: stateSymbol, accessibilityDescription: nil)
        state.isEnabled = false
        menu.addItem(state)
        menu.addItem(.separator())

        menu.addItem(action(lang.string("statusbar.showWindow"), #selector(showWindow)))
        let takeoverTitle = model.takeoverEnabled ? lang.string("action.pause") : lang.string("action.enable")
        menu.addItem(action(takeoverTitle, #selector(toggleTakeover)))
        menu.addItem(.separator())
        menu.addItem(action(lang.string("action.quitApp"), #selector(quitApp)))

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

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
