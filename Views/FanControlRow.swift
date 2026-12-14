import SwiftUI

// MARK: - Individual Fan Control Card
struct FanControlRow: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.fan == rhs.fan && lhs.authorized == rhs.authorized &&
        lhs.profileRunning == rhs.profileRunning && lhs.pendingMode == rhs.pendingMode &&
        lhs.failed == rhs.failed && lhs.viewModel === rhs.viewModel
    }
    let fan: FanJSON
    let viewModel: FanViewModel
    let authorized: Bool
    let profileRunning: Bool
    let pendingMode: Int?
    let failed: Bool

    @State private var sliderVal: Double
    @State private var isEditingSlider = false
    @AppStorage(MenuBarOptions.Key.fanStyle) private var fanStyle = FanStyle.round

    init(fan: FanJSON, viewModel: FanViewModel) {
        self.fan = fan
        self.viewModel = viewModel
        authorized = viewModel.isAuthorized
        profileRunning = viewModel.isProfileControlRunning
        pendingMode = viewModel.modeFeedback[fan.id]
        failed = viewModel.modeFeedback.failed.contains(fan.id)
        let upper = Double(max(fan.maxSpeed, fan.minSpeed))
        _sliderVal = State(initialValue: Double(fan.targetSpeed).clamped(to: Double(fan.minSpeed)...upper))
    }

    private var speedRange: ClosedRange<Double> {
        Double(fan.minSpeed)...Double(max(fan.maxSpeed, fan.minSpeed))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                FanGauge(style: fanStyle, percent: Int((fan.speedRatio * 100).rounded()))
                    .equatable()

                VStack(alignment: .leading, spacing: 4) {
                    Text(fan.name)
                        .font(.headline)
                        .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(verbatim: "\(fan.currentSpeed)")
                            .font(.system(size: 30, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("RPM")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)

                    Picker("Mode", selection: Binding(
                        // macOS also reports mode 3, which is automatic as well.
                        get: { pendingMode ?? (fan.isManual ? 1 : 0) },
                        set: { viewModel.changeFanMode(fanId: fan.id, mode: $0) }
                    )) {
                        Text("Auto").tag(0)
                        Text("Manual").tag(1)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                    .disabled(!authorized)
                    .help(profileRunning
                        ? L10n.text("Manual changes turn profile control off.") : "")
                }
                Spacer(minLength: 0)
            }

            if pendingMode != nil {
                Label("Changing fan mode…", systemImage: "clock")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if failed {
                Label("Could not confirm fan mode. Try again.", systemImage: "exclamationmark.triangle")
                    .font(.callout)
            }

            if fan.isManual {
                VStack(spacing: 8) {
                    HStack {
                        Text("Target Speed")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(verbatim: "\(L10n.format("%d RPM", Int(sliderVal.rounded()))) (\(Int(speedPercentage.rounded()))%)")
                            .fontWeight(.medium)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .font(.callout)

                    // Without `step`, which would draw a tick mark for every 50 RPM.
                    Slider(
                        value: Binding(
                            get: { sliderVal.clamped(to: speedRange) },
                            set: { sliderVal = (($0 / 50).rounded() * 50).clamped(to: speedRange) }
                        ),
                        in: Double(fan.minSpeed)...Double(max(fan.maxSpeed, fan.minSpeed + 1))
                    ) {
                        Text("Target Speed")
                    } onEditingChanged: { editing in
                        isEditingSlider = editing
                        if !editing {
                            sliderVal = sliderVal.clamped(to: speedRange)
                            viewModel.changeFanSpeed(fanId: fan.id, speed: Int(sliderVal.rounded()))
                        }
                    }
                    .labelsHidden()
                    .accessibilityValue(Text(verbatim: L10n.format("%d RPM", Int(sliderVal.rounded()))))

                    GlassGroup {
                        HStack(spacing: 8) {
                            presetButton(L10n.text("Min"), 0)
                            presetButton("20%", 0.2)
                            presetButton("50%", 0.5)
                            presetButton("80%", 0.8)
                            presetButton(L10n.text("Max"), 1)
                        }
                    }
                }
                .disabled(!authorized || pendingMode != nil)
            } else if pendingMode == nil {
                Label("Mac system thermal controller is managing this fan.", systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(fan.name)
        // Keep slider synchronized with system status updates if user is not actively dragging it
        .onChange(of: fan.targetSpeed) { newTarget in
            if !isEditingSlider {
                sliderVal = Double(newTarget).clamped(to: speedRange)
            }
        }
        .onChange(of: fan.isManual) { _ in
            if !isEditingSlider {
                sliderVal = Double(fan.targetSpeed).clamped(to: speedRange)
            }
        }
    }

    private var speedPercentage: Double {
        let range = Double(fan.maxSpeed - fan.minSpeed)
        guard range > 0 else { return 0 }
        // A resting fan may report a target below its adjustable range.
        return ((sliderVal - Double(fan.minSpeed)) / range * 100).clamped(to: 0...100)
    }

    private func presetButton(_ title: String, _ fraction: Double) -> some View {
        Button {
            sliderVal = (Double(fan.minSpeed) + Double(fan.maxSpeed - fan.minSpeed) * fraction).clamped(to: speedRange)
            viewModel.changeFanSpeed(fanId: fan.id, speed: Int(sliderVal.rounded()))
        } label: {
            Text(verbatim: title)
                .font(.callout)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
        }
        .glassButton()
        .controlSize(.small)
    }
}
