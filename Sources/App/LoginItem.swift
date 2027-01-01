import ServiceManagement
import SwiftUI

/// Opening the app when the Mac starts. The system keeps this setting, so it is asked every time
/// and also right after it was changed in System Settings.
@MainActor
final class LoginItem: ObservableObject {
    enum State { case off, on, needsApproval }

    @Published private(set) var state = State.off
    @Published private(set) var failed = false
    private let read: () -> State
    private let write: (Bool) throws -> Void

    init(read: @escaping () -> State = LoginItem.system, write: @escaping (Bool) throws -> Void = LoginItem.change) {
        self.read = read
        self.write = write
        state = read()
    }

    func refresh() { (state, failed) = (read(), false) }

    func set(_ on: Bool) {
        do {
            try write(on)
            refresh()
        } catch {
            NSLog("Farpoint could not change the login item: \(error)")
            refresh()
            // Waiting for approval is reported as an error too.
            failed = on && state == .off || !on && state != .off
        }
    }

    nonisolated static func system() -> State {
        switch SMAppService.mainApp.status {
        case .enabled: return .on
        case .requiresApproval: return .needsApproval
        default: return .off
        }
    }

    nonisolated static func change(_ on: Bool) throws {
        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }
}

struct LoginToggle: View {
    @ObservedObject var login: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Open when the Mac starts", isOn: Binding(get: { login.state != .off }, set: { login.set($0) }))
                .toggleStyle(SmallSwitch())
            if login.state == .needsApproval {
                Button("Allow it in System Settings…") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link).font(.system(size: 11))
            } else if login.failed {
                Text("The Mac did not accept the change").font(.system(size: 11)).foregroundStyle(.red)
            }
        }
        .onAppear { login.refresh() }
    }
}
