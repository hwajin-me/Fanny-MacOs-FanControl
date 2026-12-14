import SwiftUI

struct MenuBarSettingsView: View {
    @ObservedObject var viewModel: FanViewModel

    @AppStorage(MenuBarOptions.Key.icon) private var icon = MenuBarIcon.fan
    @AppStorage(MenuBarOptions.Key.fanStyle) private var fanStyle = FanStyle.round
    @AppStorage(MenuBarOptions.Key.animates) private var animates = false
    @AppStorage(MenuBarOptions.Key.animatesOnBattery) private var animatesOnBattery = false
    @AppStorage(MenuBarOptions.Key.color) private var color = MenuBarColor.monochrome
    @AppStorage(MenuBarOptions.Key.customColor) private var customColor = MenuBarOptions.defaultCustomColor
    @AppStorage(MenuBarOptions.Key.showsSpeed) private var showsSpeed = true
    @AppStorage(MenuBarOptions.Key.speedFormat) private var speedFormat = MenuBarSpeedFormat.full
    @AppStorage(MenuBarOptions.Key.fanSource) private var fanSource = MenuBarFanSource.first
    @AppStorage(MenuBarOptions.Key.showsCPU) private var showsCPU = false
    @AppStorage(MenuBarOptions.Key.showsGPU) private var showsGPU = false
    @AppStorage(MenuBarOptions.Key.showsBattery) private var showsBattery = false

    /// Closing the window only hides it, so the preview has to stop by itself.
    @State private var isWindowVisible = true

    private var options: MenuBarOptions {
        MenuBarOptions(
            icon: icon, fanStyle: fanStyle, animates: animates, animatesOnBattery: animatesOnBattery, color: color, customColor: customColor,
            showsSpeed: showsSpeed, speedFormat: speedFormat, fanSource: fanSource,
            showsCPU: showsCPU, showsGPU: showsGPU, showsBattery: showsBattery
        )
    }

    var body: some View {
        let content = options.content(for: viewModel.live)
        Form {
            Section {
                HStack(spacing: 12) {
                    preview(content, scheme: .light)
                    preview(content, scheme: .dark)
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            } header: {
                Text("Preview")
            }

            Section {
                HStack(spacing: 10) {
                    ForEach(MenuBarIcon.allCases) { iconButton($0, color: content.color) }
                }
                if icon == .fan {
                    FanStylePicker()
                }
                Toggle(isOn: $animates) {
                    Text("Animate icon")
                    Text("The fan spins and the dot blinks faster as fan speed rises. Both rest while the fans are stopped.")
                }
                .disabled(icon == .none || icon == .ring)
                if animates && icon != .none && icon != .ring {
                    Toggle(isOn: $animatesOnBattery) {
                        Text("Animate on battery")
                        Text("Animation keeps waking the processor. It always rests in Low Power Mode.")
                    }
                }
                Picker("Color", selection: $color) {
                    ForEach(MenuBarColor.allCases) { Text($0.label).tag($0) }
                }
                .disabled(icon == .none)
                if icon != .none && color == .custom {
                    ColorPicker("Custom color", selection: Binding(
                        get: { Color(nsColor: NSColor(hex: customColor) ?? .systemGreen) },
                        set: { customColor = NSColor($0).hex ?? customColor }
                    ), supportsOpacity: false)
                }
            } header: {
                Text("Icon")
            }

            Section {
                Toggle("Fan Speed", isOn: $showsSpeed)
                if showsSpeed {
                    Picker("Format", selection: $speedFormat) {
                        ForEach(MenuBarSpeedFormat.allCases) {
                            Text(verbatim: $0.string(for: sampleFan)).tag($0)
                        }
                    }
                    if viewModel.fans.count > 1 {
                        Picker("Fan", selection: $fanSource) {
                            ForEach(MenuBarFanSource.allCases) { Text($0.label).tag($0) }
                        }
                    }
                }
            } header: {
                Text("Fan Speed")
            }

            Section {
                Toggle("CPU Temperature", isOn: $showsCPU)
                Toggle("GPU Temperature", isOn: $showsGPU)
                Toggle("Battery Temperature", isOn: $showsBattery)
            } header: {
                Text("Temperatures")
            } footer: {
                Text("If nothing is selected, the fan icon is shown so that the menu stays reachable.")
            }
        }
        .formStyle(.grouped)
        .onReceive(viewModel.$isWindowVisible) { isWindowVisible = $0 }
    }

    /// A fixed example keeps the format menu from changing while it is open.
    private var sampleFan: FanJSON {
        FanJSON(id: 0, name: "", currentSpeed: 2400, minSpeed: 1200, maxSpeed: 6000, targetSpeed: 2400, mode: 0)
    }

    private func preview(_ content: MenuBarOptions.Content, scheme: ColorScheme) -> some View {
        HStack(spacing: 4) {
            AnimatedMenuBarIcon(content: content, style: fanStyle, animates: animates && isWindowVisible)
            if let title = content.title {
                Text(verbatim: title).monospacedDigit().lineLimit(1)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(scheme == .dark ? Color.white : Color.black)
        .frame(maxWidth: .infinity, minHeight: 30)
        .background(
            LinearGradient(
                colors: scheme == .dark
                    ? [Color(red: 0.10, green: 0.14, blue: 0.28), Color(red: 0.22, green: 0.14, blue: 0.32)]
                    : [Color(red: 0.78, green: 0.88, blue: 0.97), Color(red: 0.93, green: 0.89, blue: 0.96)],
                startPoint: .leading, endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
        .accessibilityHidden(true)
    }

    private func iconButton(_ option: MenuBarIcon, color: NSColor?) -> some View {
        let selected = icon == option
        return Button {
            icon = option
        } label: {
            VStack(spacing: 6) {
                Group {
                    if let image = MenuBarIconRenderer.image(for: option, style: fanStyle, level: 0.65, color: color) {
                        Image(nsImage: image)
                    } else {
                        Text(verbatim: "123").font(.system(size: 12, weight: .medium)).monospacedDigit()
                    }
                }
                .frame(height: 20)
                Text(option.label).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        // Without this, every option would also be read as the app name of its image.
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Chooses the blade shape used in the menu bar and on the dashboard.
struct FanStylePicker: View {
    @AppStorage(MenuBarOptions.Key.fanStyle) private var fanStyle = FanStyle.round

    var body: some View {
        LabeledContent("Fan style") {
            HStack(spacing: 8) {
                ForEach(FanStyle.allCases) { style in
                    let selected = style == fanStyle
                    Button {
                        fanStyle = style
                    } label: {
                        HStack(spacing: 6) {
                            if let image = MenuBarIconRenderer.image(for: .fan, style: style, color: nil) {
                                Image(nsImage: image)
                            }
                            Text(style.label).lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .contentShape(Capsule())
                        .background(Capsule().fill(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05)))
                        .overlay(Capsule().strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                    .accessibilityLabel(style.label)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }
}

/// In-window version of the menu bar animation, at a fixed sample speed.
private struct AnimatedMenuBarIcon: View {
    let content: MenuBarOptions.Content
    let style: FanStyle
    let animates: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let frames = MenuBarIconRenderer.frames(for: content, style: style)
        if animates && !reduceMotion && frames.count > 1 {
            let interval = content.icon == .fan ? 1.0 / 7 : 0.75
            TimelineView(.periodic(from: .now, by: interval)) { context in
                Image(nsImage: frames[Int(context.date.timeIntervalSinceReferenceDate / interval) % frames.count])
            }
        } else if let image = frames.first {
            Image(nsImage: image)
        }
    }
}
