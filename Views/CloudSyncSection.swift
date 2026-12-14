import SwiftUI

/// Switch and state of the settings synchronization, shown on the settings page.
struct CloudSyncSection: View {
    @ObservedObject private var sync = CloudSync.shared

    var body: some View {
        Section {
            Toggle(isOn: Binding(
                get: { sync.isEnabled || sync.needsChoice || sync.status == .syncing },
                set: { $0 ? sync.enable() : sync.disable() }
            )) {
                Text("Sync settings with iCloud")
                Text("Shares profiles, curves, response and menu bar settings between your Macs through iCloud Drive. Each Mac keeps its own switch for profile control.")
            }
            .confirmationDialog("iCloud already has settings", isPresented: $sync.needsChoice) {
                Button("Use Settings from iCloud") { sync.finishEnabling(with: .cloud) }
                Button("Use Settings from This Mac") { sync.finishEnabling(with: .thisMac) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The other settings are replaced.")
            }
            switch sync.status {
            case .idle: EmptyView()
            case .syncing:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Syncing…").foregroundStyle(.secondary)
                }
            case .synced(let date):
                LabeledContent("Last synced") { Text(date, style: .time) }
            case .failed(let message):
                HStack {
                    Text(message)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if sync.isEnabled {
                        Button("Try Again") { sync.sync() }
                            .fixedSize()
                    }
                }
            }
        } header: {
            Text(verbatim: "iCloud")
        }
    }
}
