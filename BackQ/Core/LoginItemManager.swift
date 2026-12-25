import ServiceManagement
import Combine

@MainActor
final class LoginItemManager: ObservableObject {
    @Published private(set) var status: SMAppService.Status
    @Published private(set) var failed = false
    var isEnabled: Bool { status == .enabled }
    var needsApproval: Bool { status == .requiresApproval }

    init() { status = SMAppService.mainApp.status }

    func refresh() {
        let next = SMAppService.mainApp.status
        guard next != status else { return }
        status = next
        failed = false
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func setEnabled(_ on: Bool) {
        refresh()
        if on && needsApproval { openSettings(); return }
        guard on != isEnabled else { return }
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            failed = false
        } catch { failed = true }
        refresh()
    }
}
