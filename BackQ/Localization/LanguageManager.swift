import SwiftUI
import Foundation

/// Three-language localization with instant switching.
///
/// - Default: follow the system display language (zh-TW/zh-HK/zh-MO map to zh-Hant).
/// - Manual override persists in UserDefaults and reloads the matching .lproj bundle
///   at runtime — no restart, no AppleLanguages hack, no private API.
@MainActor
final class LanguageManager: ObservableObject {
    struct SupportedLanguage: Identifiable {
        let code: String
        let native: String
        var id: String { code }
    }

    static let supported: [SupportedLanguage] = [
        .init(code: "en", native: "English"),
        .init(code: "zh-Hans", native: "简体中文"),
        .init(code: "zh-Hant", native: "繁體中文"),
    ]

    /// "system" or one of the supported codes.
    @Published var selection: String {
        didSet {
            defaults.set(selection, forKey: "appLanguage")
            resolve()
        }
    }

    /// Shared instance so the AppDelegate / status bar controller follow the
    /// same language the main window uses.
    static let shared = LanguageManager()
    @Published private(set) var effectiveCode: String = "en"
    @Published private(set) var locale: Locale = Locale(identifier: "en")
    private(set) var bundle: Bundle = .main

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: "appLanguage") ?? "system"
        selection = Self.supported.contains { $0.code == saved } ? saved : "system"
        if saved != selection { defaults.set(selection, forKey: "appLanguage") }
        resolve()
    }

    func string(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    private func resolve() {
        let code = selection == "system" ? Self.matchSystemLanguage() : selection
        effectiveCode = code
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let langBundle = Bundle(path: path) {
            bundle = langBundle
        } else {
            bundle = .main
        }
        locale = Locale(identifier: code)
    }

    static func matchSystemLanguage(_ preferences: [String] = Locale.preferredLanguages) -> String {
        for language in preferences {
            let parts = language.lowercased().split(separator: "-")
            if parts.first == "en" { return "en" }
            guard parts.first == "zh" else { continue }
            if parts.contains("hans") { return "zh-Hans" }
            if parts.contains(where: { ["hant", "tw", "hk", "mo"].contains($0) }) { return "zh-Hant" }
            return "zh-Hans"
        }
        return "en"
    }
}
