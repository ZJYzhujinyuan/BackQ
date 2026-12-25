import AppKit
import UniformTypeIdentifiers

/// User-configurable takeover rules, persisted locally in UserDefaults.
/// Nothing here ever leaves the machine.
@MainActor
final class AppRuleStore: ObservableObject {
    enum Mode: String {
        case global
        case list
    }

    @Published var mode: Mode { didSet { persist(); onChange?() } }
    @Published var excludedBundleIDs: [String] { didSet { persist(); onChange?() } }
    @Published var includedBundleIDs: [String] { didSet { persist(); onChange?() } }

    private let defaults: UserDefaults
    var onChange: (() -> Void)?
    /// LaunchServices lookups are not free and SwiftUI re-evaluates every row on
    /// each render, so names and icons are resolved once per bundle ID.
    private var nameCache: [String: String] = [:]
    private var iconCache: [String: NSImage] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = Mode(rawValue: defaults.string(forKey: "ruleMode") ?? "") ?? .global
        excludedBundleIDs = defaults.stringArray(forKey: "excludedBundleIDs") ?? []
        // Well-known apps that force "hold ⌘Q to quit". Everything else can be
        // added from the running-apps picker, which reads real bundle identifiers.
        includedBundleIDs = defaults.stringArray(forKey: "includedBundleIDs")
            ?? ["com.tencent.xinWeChat", "com.tencent.qq"]
    }

    var activeBundleIDs: Set<String> {
        mode == .global ? Set(excludedBundleIDs) : Set(includedBundleIDs)
    }

    private func persist() {
        defaults.set(mode.rawValue, forKey: "ruleMode")
        defaults.set(excludedBundleIDs, forKey: "excludedBundleIDs")
        defaults.set(includedBundleIDs, forKey: "includedBundleIDs")
    }

    func add(_ bundleID: String) {
        guard !bundleID.isEmpty else { return }
        if mode == .global {
            if !excludedBundleIDs.contains(bundleID) { excludedBundleIDs.append(bundleID) }
        } else {
            if !includedBundleIDs.contains(bundleID) { includedBundleIDs.append(bundleID) }
        }
    }

    func remove(_ bundleID: String) {
        switch mode {
        case .global: excludedBundleIDs.removeAll { $0 == bundleID }
        case .list: includedBundleIDs.removeAll { $0 == bundleID }
        }
    }

    func displayName(for bundleID: String) -> String {
        if let cached = nameCache[bundleID] { return cached }
        let resolved: String
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleID }),
           let name = running.localizedName {
            resolved = name
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            resolved = FileManager.default.displayName(atPath: url.path)
        } else {
            resolved = bundleID
        }
        nameCache[bundleID] = resolved
        return resolved
    }

    func icon(for bundleID: String) -> NSImage {
        if let cached = iconCache[bundleID] { return cached }
        let resolved: NSImage
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            resolved = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            resolved = NSWorkspace.shared.icon(for: .applicationBundle)
        }
        iconCache[bundleID] = resolved
        return resolved
    }
}