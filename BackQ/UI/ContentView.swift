import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var rules: AppRuleStore
    @EnvironmentObject var permission: PermissionManager
    @EnvironmentObject var loginItem: LoginItemManager
    @EnvironmentObject var lang: LanguageManager

    var body: some View {
        ZStack(alignment: .bottom) {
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
                .padding(.bottom, 56)
            }
            floatingBar
                .padding(.horizontal, 18)
                .padding(.bottom, 14)
        }
        .frame(width: 480, height: 720)
        .environment(\.locale, lang.locale)
    }

    /// 全窗唯一的玻璃层：悬浮在内容之上、承载主操作的底栏。
    private var floatingBar: some View {
        HStack(spacing: 10) {
            Circle().fill(statusColor).frame(width: 8, height: 8)
            Text(statusText).font(.callout.weight(.semibold))
            Spacer(minLength: 12)
            Button {
                model.takeoverEnabled.toggle()
            } label: {
                Label(
                    model.takeoverEnabled ? lang.string("action.pause") : lang.string("action.enable"),
                    systemImage: model.takeoverEnabled ? "pause.fill" : "play.fill"
                )
                .font(.callout.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.10), in: .capsule)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image("LogoMark")
                .resizable()
                .interpolation(.high)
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

    private var showsEngineUnavailable: Bool {
        permission.isTrusted && model.takeoverEnabled && model.engineState == .unavailable
    }

    private var statusText: String {
        if !permission.isTrusted { return lang.string("status.needsPermission") }
        if showsEngineUnavailable { return lang.string("status.unavailable") }
        if model.isActivelyIntercepting { return lang.string("status.active") }
        return lang.string("status.paused")
    }

    private var statusColor: Color {
        if !permission.isTrusted { return .gray }
        if showsEngineUnavailable { return .red }
        return model.isActivelyIntercepting ? .green : .orange
    }

    private var statusCard: some View {
        Card {
            HStack(spacing: 8) {
                if permission.isTrusted {
                    Label(lang.string("permission.granted"), systemImage: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Text(lang.string("session.title")).font(.caption).foregroundStyle(.secondary)
                Text(String(format: lang.string("session.count"), "\(model.sessionCount)"))
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            Text(lang.string("status.closeHint"))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if showsEngineUnavailable {
                Divider().opacity(0.4)
                HStack(spacing: 10) {
                    Label(lang.string("status.unavailableHint"), systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button(lang.string("action.retry")) {
                        model.retryEngine()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private var permissionCard: some View {
        Card {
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
                .buttonStyle(.borderedProminent)
                Button(lang.string("permission.recheck")) {
                    permission.refresh()
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var currentList: [String] {
        rules.mode == .global ? rules.excludedBundleIDs : rules.includedBundleIDs
    }

    private var runningAppsToAdd: [NSRunningApplication] {
        let listed = Set(currentList)
        var seen = listed
        return NSWorkspace.shared.runningApplications
            .filter {
                guard $0.activationPolicy == .regular, let id = $0.bundleIdentifier,
                      !id.isEmpty, !AppModel.protectedBundleIDs.contains(id) else { return false }
                return seen.insert(id).inserted
            }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    /// 系统分段控件：材质、键盘操作与 AX 状态全部交给系统。
    private var scopeSwitch: some View {
        Picker(lang.string("scope.title"), selection: $rules.mode) {
            Text(lang.string("scope.global")).tag(AppRuleStore.Mode.global)
            Text(lang.string("scope.list")).tag(AppRuleStore.Mode.list)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }

    private var scopeCard: some View {
        Card {
            HStack(spacing: 12) {
                Text(lang.string("scope.title")).font(.headline)
                Spacer(minLength: 12)
                scopeSwitch
            }
            Text(lang.string(rules.mode == .global ? "scope.global.hint" : "scope.list.hint"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(lang.string(rules.mode == .global ? "list.excluded" : "list.included"))
                .font(.subheadline).bold()
                .padding(.top, 2)
            if currentList.isEmpty {
                HStack(spacing: 0) {
                    Text(lang.string("list.empty"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 12)
                    addAppMenu
                }
            } else {
                ForEach(currentList, id: \.self) { bundleID in
                    HStack(spacing: 10) {
                        Image(nsImage: rules.icon(for: bundleID))
                            .resizable()
                            .frame(width: 24, height: 24)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(rules.displayName(for: bundleID)).font(.callout).lineLimit(1)
                                .help(rules.displayName(for: bundleID))
                            Text(bundleID).lineLimit(1).truncationMode(.middle).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 12)
                        Button {
                            rules.remove(bundleID)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(lang.string("list.remove") + " " + rules.displayName(for: bundleID))
                        .help(lang.string("list.remove"))
                    }
                }
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    addAppMenu
                }
            }
            Text(lang.string("protected.note"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var addAppMenu: some View {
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

    private var languageCard: some View {
        Card {
            HStack {
                Text(lang.string("language.title")).font(.headline)
                Spacer()
                Picker(lang.string("language.title"), selection: $lang.selection) {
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
        Card {
            Text(lang.string("settings.title")).font(.headline)

            settingRow(lang.string("settings.appearance")) {
                Picker(lang.string("settings.appearance"), selection: $model.appearanceMode) {
                    Text(lang.string("settings.dark")).tag(AppearanceMode.dark)
                    Text(lang.string("settings.light")).tag(AppearanceMode.light)
                    Text(lang.string("settings.auto")).tag(AppearanceMode.system)
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
            Text(lang.string("settings.appearanceHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().opacity(0.4)

            settingRow(lang.string("settings.launchAtLogin"), isOn: Binding(
                get: { loginItem.isEnabled },
                set: { loginItem.setEnabled($0) }
            ))
            Text(lang.string("settings.launchHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if loginItem.needsApproval {
                Text(lang.string("settings.approval")).font(.caption)
                Button(lang.string("permission.openSettings")) { loginItem.openSettings() }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if loginItem.failed || loginItem.status == .notFound {
                Text(lang.string("settings.loginError")).font(.caption).foregroundStyle(.red)
            }

            Divider().opacity(0.4)

            settingRow(lang.string("settings.silentLaunch"), isOn: $model.silentLaunch)
            Text(lang.string("settings.silentLaunchHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().opacity(0.4)

            settingRow(lang.string("settings.statusBar"), isOn: $model.showStatusBar)
            Text(lang.string("settings.statusBarHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().opacity(0.4)

            settingRow(lang.string("settings.quitGuard"), isOn: $model.quitGuardEnabled)
            Text(lang.string("settings.quitGuardHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().opacity(0.4)

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Button(lang.string("action.quitApp")) {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.glass)
                .foregroundStyle(.red)
            }
        }
    }

    /// 标签左、任意控件右，所有控件落在同一条右侧基线上。
    private func settingRow<Trailing: View>(_ title: String,
                                            @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 0) {
            Text(title)
            Spacer(minLength: 12)
            trailing()
        }
    }

    /// 标签左、控件右，所有开关的控制点落在同一条右侧基线上。
    private func settingRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 0) {
            Text(title)
            Spacer(minLength: 12)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }

    private var sessionCard: some View {
        Card {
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
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text(lang.string("about.title")).font(.headline)
            Link(Project.url.absoluteString, destination: Project.url)
                .font(.callout)
                .accessibilityLabel(lang.string("about.project"))
            Text(lang.string("footer.offline"))
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(String(format: lang.string("footer.version"),
                        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 内容层卡片：用标准材质而不是 Liquid Glass（玻璃层只留给悬浮控件）。
struct Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5)
            )
    }
}
