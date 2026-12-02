import SwiftUI
import Foundation

/// 16-language localization with instant switching.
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
        .init(code: "zh-Hans", native: "简体中文"),
        .init(code: "zh-Hant", native: "繁體中文"),
        .init(code: "en", native: "English"),
        .init(code: "ja", native: "日本語"),
        .init(code: "ko", native: "한국어"),
        .init(code: "fr", native: "Français"),
        .init(code: "de", native: "Deutsch"),
        .init(code: "es", native: "Español"),
        .init(code: "pt-BR", native: "Português (Brasil)"),
        .init(code: "it", native: "Italiano"),
        .init(code: "ru", native: "Русский"),
        .init(code: "ar", native: "العربية"),
        .init(code: "th", native: "ไทย"),
        .init(code: "vi", native: "Tiếng Việt"),
        .init(code: "id", native: "Bahasa Indonesia"),
        .init(code: "tr", native: "Türkçe"),
    ]

    /// "system" or one of the supported codes.
    @Published var selection: String {
        didSet {
            UserDefaults.standard.set(selection, forKey: "appLanguage")
            resolve()
        }
    }

    /// Shared instance so the AppDelegate / status bar controller follow the
    /// same language the main window uses.
    static let shared = LanguageManager()
    @Published private(set) var effectiveCode: String = "en"
    @Published private(set) var locale: Locale = Locale(identifier: "en")
    @Published private(set) var layoutDirection: LayoutDirection = .leftToRight
    private(set) var bundle: Bundle = .main

    init() {
        selection = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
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
        layoutDirection = Locale.Language(identifier: code).characterDirection == .rightToLeft
            ? .rightToLeft
            : .leftToRight
    }

    static func matchSystemLanguage() -> String {
        for preferred in Locale.preferredLanguages {
            let lower = preferred.lowercased()
            if lower.hasPrefix("zh") {
                if lower.contains("hant") || lower.contains("tw") || lower.contains("hk") || lower.contains("mo") {
                    return "zh-Hant"
                }
                return "zh-Hans"
            }
            if let exact = supported.first(where: { $0.code.lowercased() == lower }) {
                return exact.code
            }
            let base = lower.split(separator: "-").first.map(String.init) ?? lower
            if let match = supported.first(where: {
                $0.code.lowercased().split(separator: "-").first.map(String.init) == base
            }) {
                return match.code
            }
        }
        return "en"
    }
}