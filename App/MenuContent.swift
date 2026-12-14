import AppKit
import SwiftUI

/// The menu that opens from the menu bar item.
struct MenuContent: View {
    @ObservedObject var viewModel: FanViewModel
    @ObservedObject private var updates = UpdateController.shared
    @Environment(\.openWindow) private var openWindow

    @AppStorage(MenuBarOptions.Key.showsSpeed) private var showsSpeed = true
    @AppStorage(MenuBarOptions.Key.showsCPU) private var showsCPU = false
    @AppStorage(MenuBarOptions.Key.showsGPU) private var showsGPU = false
    @AppStorage(MenuBarOptions.Key.showsBattery) private var showsBattery = false
    @AppStorage(MenuBarOptions.Key.icon) private var icon = MenuBarIcon.fan
    @AppStorage(MenuBarOptions.Key.animates) private var animates = false

    var body: some View {
        ForEach(viewModel.fans) { fan in
            Button(L10n.format(
                "%@ — %d RPM (%@)",
                fan.name,
                fan.currentSpeed,
                L10n.text(fan.isManual ? "Manual" : "Auto")
            )) {
                openMainWindow()
            }
        }

        if let battery = viewModel.batteryTemp {
            Button(L10n.format("Battery temperature: %.1f°C", battery)) {
                openMainWindow()
            }
        }

        Divider()

        Button("Open Fan Control Center...") {
            openMainWindow()
        }

        Button("Reset All to Auto") {
            viewModel.resetAll()
        }
        .disabled(!viewModel.isAuthorized)

        Divider()

        if viewModel.isRulesEngineEnabled && viewModel.profiles.count > 1 {
            Picker("Profile", selection: $viewModel.pinnedProfileID) {
                Text("Automatic").tag(UUID?.none)
                ForEach(viewModel.profiles.filter { $0.isEnabled || $0.isDefault }) { Text($0.displayName).tag(Optional($0.id)) }
            }
            .disabled(!viewModel.isAuthorized)
            Divider()
        }

        Group {
            Button("Manual: 20% Speed") { viewModel.setAllToPercentage(0.20) }
            Button("Manual: 40% Speed") { viewModel.setAllToPercentage(0.40) }
            Button("Manual: 50% Speed") { viewModel.setAllToPercentage(0.50) }
            Button("Manual: 80% Speed") { viewModel.setAllToPercentage(0.80) }
            Button("Manual: MAX Speed") { viewModel.setAllToPercentage(1.00) }
        }
        // Without the authorized helper these would do nothing, and say nothing.
        .disabled(!viewModel.isAuthorized)

        Divider()

        Menu("Show in Menu Bar") {
            Picker("Icon", selection: $icon) {
                ForEach(MenuBarIcon.allCases) { Text($0.label).tag($0) }
            }
            Toggle("Animate icon", isOn: $animates)
            Divider()
            Toggle("Fan Speed", isOn: $showsSpeed)
            Toggle("CPU Temperature", isOn: $showsCPU)
            Toggle("GPU Temperature", isOn: $showsGPU)
            Toggle("Battery Temperature", isOn: $showsBattery)
            Divider()
            Button("More Options…") {
                viewModel.selectedPage = .menuBar
                openMainWindow()
            }
        }

        Divider()

        if case .available(let release) = updates.state {
            Button(L10n.format("Update to %@…", release.tagName)) {
                viewModel.selectedPage = .settings
                openMainWindow()
            }
        }

        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = MainWindowDelegate.shared.window {
            window.makeKeyAndOrderFront(nil)
        } else {
            // macOS does not restore the window if it was closed when the app last quit.
            openWindow(id: MainWindowDelegate.windowID)
        }
    }
}
