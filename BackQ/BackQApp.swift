import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct BackQApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()
    @StateObject private var lang = LanguageManager()

    var body: some Scene {
        WindowGroup {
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