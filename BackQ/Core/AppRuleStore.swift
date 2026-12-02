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

    @Published var mode: Mode { didSet { persist() } }
    @Published var excludedBundleIDs: [String] { didSet { persist() } }
    @Published var includedBundleIDs: [String] { didSet { persist() } }

    private let defaults = UserDefaults.standard

    init() {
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
        if mode == .global {
            if !excludedBundleIDs.contains(bundleID) { excludedBundleIDs.append(bundleID) }
        } else {
            if !includedBundleIDs.contains(bundleID) { includedBundleIDs.append(bundleID) }
        }
    }

    func remove(_ bundleID: String) {
        excludedBundleIDs.removeAll { $0 == bundleID }
        includedBundleIDs.removeAll { $0 == bundleID }
    }

    func displayName(for bundleID: String) -> String {
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleID }),
           let name = running.localizedName {
            return name
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path)
        }
        return bundleID
    }

    func icon(for bundleID: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }
}