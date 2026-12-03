import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var rules: AppRuleStore
    @EnvironmentObject var permission: PermissionManager
    @EnvironmentObject var loginItem: LoginItemManager
    @EnvironmentObject var lang: LanguageManager

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                statusCard
                if !permission.isTrusted { permissionCard }
                scopeCard
                languageCard
                settingsCard
                sessionCard
                footer
            }
            .padding(18)
        }
        .frame(width: 480, height: 720)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSImage(named: "LogoMark") ?? NSImage())
                .resizable()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(lang.string("app.title"))
                    .font(.title2).bold()
                Text("BackQ · " + lang.string("app.tagline"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var statusText: String {
        if !permission.isTrusted { return lang.string("status.needsPermission") }
        if model.isActivelyIntercepting { return lang.string("status.active") }
        return lang.string("status.paused")
    }

    private var statusColor: Color {
        if !permission.isTrusted { return .gray }
        return model.isActivelyIntercepting ? .green : .orange
    }

    private var statusCard: some View {
        GlassCard {
            HStack(spacing: 8) {
                Circle().fill(statusColor).frame(width: 10, height: 10)
                Text(statusText).font(.headline)
                Spacer()
                if permission.isTrusted {
                    Label(lang.string("permission.granted"), systemImage: "checkmark.seal.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                Button {
                    model.takeoverEnabled.toggle()
                } label: {
                    Label(
                        model.takeoverEnabled ? lang.string("action.pause") : lang.string("action.enable"),
                        systemImage: model.takeoverEnabled ? "pause.fill" : "play.fill"
                    )
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                }
                .buttonStyle(.glass)
            }
            HStack {
                Text(lang.string("session.title")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(String(format: lang.string("session.count"), "\(model.sessionCount)"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(lang.string("status.closeHint"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var permissionCard: some View {
        GlassCard {
            Label(lang.string("permission.title"), systemImage: "lock.shield")
                .font(.headline)
            Text(lang.string("permission.body"))
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Spacer()
                Button(lang.string("permission.openSettings")) {
                    permission.openSystemSettings()
                }
                .buttonStyle(.glass)
                Button(lang.string("permission.recheck")) {
                    permission.refresh()
                }
                .buttonStyle(.glass)
            }
        }
    }

    private var currentList: [String] {
        rules.mode == .global ? rules.excludedBundleIDs : rules.includedBundleIDs
    }

    private var runningAppsToAdd: [NSRunningApplication] {
        let listed = Set(currentList)
        return NSWorkspace.shared.runningApplications
            .filter {
                $0.activationPolicy == .regular
                    && $0.bundleIdentifier != Bundle.main.bundleIdentifier
                    && !listed.contains($0.bundleIdentifier ?? "")
            }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    private var scopeCard: some View {
        GlassCard {
            Text(lang.string("scope.title")).font(.headline)
            Picker("", selection: $rules.mode) {
                Text(lang.string("scope.global")).tag(AppRuleStore.Mode.global)
                Text(lang.string("scope.list")).tag(AppRuleStore.Mode.list)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(lang.string(rules.mode == .global ? "scope.global.hint" : "scope.list.hint"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(lang.string(rules.mode == .global ? "list.excluded" : "list.included"))
                .font(.subheadline).bold()
            if currentList.isEmpty {
                Text(lang.string("list.empty"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(currentList, id: \.self) { bundleID in
                    HStack(spacing: 10) {
                        Image(nsImage: rules.icon(for: bundleID))
                            .resizable()
                            .frame(width: 24, height: 24)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(rules.displayName(for: bundleID)).font(.callout)
                            Text(bundleID).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            rules.remove(bundleID)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help(lang.string("list.remove"))
                    }
                }
            }
            HStack {
                Spacer()
                Menu {
                    ForEach(runningAppsToAdd, id: \.processIdentifier) { app in
                        Button(app.localizedName ?? app.bundleIdentifier ?? "?") {
                            if let bundleID = app.bundleIdentifier {
                                rules.add(bundleID)
                            }
                        }
                    }
                } label: {
                    Label(lang.string("list.add"), systemImage: "plus")
                }
            }
            Text(lang.string("protected.note"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var languageCard: some View {
        GlassCard {
            HStack {
                Text(lang.string("language.title")).font(.headline)
                Spacer()
                Picker("", selection: $lang.selection) {
                    Text(lang.string("language.system")).tag("system")
                    Divider()
                    ForEach(LanguageManager.supported) { item in
                        Text(item.native).tag(item.code)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
        }
    }

    private var settingsCard: some View {
        GlassCard {
            Text(lang.string("settings.title")).font(.headline)
            Toggle(lang.string("settings.launchAtLogin"), isOn: Binding(
                get: { loginItem.isEnabled },
                set: { loginItem.setEnabled($0) }
            ))
            .toggleStyle(.switch)
            Text(lang.string("settings.launchHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let error = loginItem.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Divider().opacity(0.4)

            Toggle(lang.string("settings.statusBar"), isOn: $model.showStatusBar)
                .toggleStyle(.switch)
            Text(lang.string("settings.statusBarHint"))
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider().opacity(0.4)

            Toggle(lang.string("settings.quitGuard"), isOn: $model.quitGuardEnabled)
                .toggleStyle(.switch)
            Text(lang.string("settings.quitGuardHint"))
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider().opacity(0.4)

            HStack {
                Spacer()
                Button(lang.string("action.quitApp")) {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
            }
        }
    }

    private var sessionCard: some View {
        GlassCard {
            Text(lang.string("log.title")).font(.headline)
            if model.recentEvents.isEmpty {
                Text(lang.string("log.empty"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.recentEvents.prefix(8)) { event in
                    HStack(spacing: 8) {
                        Image(systemName: event.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(event.success ? Color.green : Color.red)
                        Text(event.appName).font(.callout)
                        Spacer()
                        Text(event.success ? lang.string("log.quit") : lang.string("log.failed"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(event.date, format: .dateTime.hour().minute().second())
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text(lang.string("footer.offline"))
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(String(format: lang.string("footer.version"),
                        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Liquid Glass card container (macOS 26+).
struct GlassCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}