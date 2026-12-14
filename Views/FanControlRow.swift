import SwiftUI

// MARK: - Individual Fan Control Card
struct FanControlRow: View {
    let fan: FanJSON
    @ObservedObject var viewModel: FanViewModel

    @State private var sliderVal: Double
    @State private var isEditingSlider = false
    @AppStorage(MenuBarOptions.Key.fanStyle) private var fanStyle = FanStyle.round

    init(fan: FanJSON, viewModel: FanViewModel) {
        self.fan = fan
        self.viewModel = viewModel
        _sliderVal = State(initialValue: Double(fan.targetSpeed))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                SpinningFanView(
                    currentSpeed: Double(fan.currentSpeed),
                    maxSpeed: Double(fan.maxSpeed),
                    style: fanStyle
                )
                    // NSViewRepresentable must be constrained explicitly; otherwise
                    // SwiftUI may offer it the entire width of a resized card.
                    .frame(width: 96, height: 96)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(fan.name)
                        .font(.headline)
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
                        get: { fan.isManual ? 1 : 0 },
                        set: { viewModel.changeFanMode(fanId: fan.id, mode: $0) }
                    )) {
                        Text("Auto").tag(0)
                        Text("Manual").tag(1)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                    .disabled(!viewModel.isAuthorized)
                    .help(viewModel.isProfileControlRunning
                        ? L10n.text("Manual changes turn profile control off.") : "")
                }
                Spacer(minLength: 0)
            }

            if fan.isManual {
                VStack(spacing: 8) {
                    HStack {
                        Text("Target Speed")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(verbatim: "\(Int(sliderVal)) RPM (\(Int(speedPercentage))%)")
                            .fontWeight(.medium)
                            .monospacedDigit()
                    }
                    .font(.callout)

                    // Without `step`, which would draw a tick mark for every 50 RPM.
                    Slider(
                        value: Binding(
                            get: { sliderVal },
                            set: { sliderVal = ($0 / 50).rounded() * 50 }
                        ),
                        in: Double(fan.minSpeed)...Double(max(fan.maxSpeed, fan.minSpeed + 1))
                    ) {
                        Text("Target Speed")
                    } onEditingChanged: { editing in
                        isEditingSlider = editing
                        if !editing {
                            sliderVal = sliderVal.clamped(to: Double(fan.minSpeed)...Double(max(fan.maxSpeed, fan.minSpeed)))
                            viewModel.changeFanSpeed(fanId: fan.id, speed: Int(sliderVal))
                        }
                    }
                    .labelsHidden()
                    .accessibilityValue(Text(verbatim: "\(Int(sliderVal)) RPM"))

                    GlassGroup {
                        HStack(spacing: 8) {
                            presetButton("Min", 0)
                            presetButton("20%", 0.2)
                            presetButton("50%", 0.5)
                            presetButton("80%", 0.8)
                            presetButton("Max", 1)
                        }
                    }
                }
                .disabled(!viewModel.isAuthorized)
            } else {
                Label("Mac system thermal controller is managing this fan.", systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
        // Keep slider synchronized with system status updates if user is not actively dragging it
        .onChange(of: fan.targetSpeed) { newTarget in
            if !isEditingSlider {
                sliderVal = Double(newTarget)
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
            sliderVal = Double(fan.minSpeed) + Double(fan.maxSpeed - fan.minSpeed) * fraction
            viewModel.changeFanSpeed(fanId: fan.id, speed: Int(sliderVal))
        } label: {
            Text(L10n.text(title))
                .font(.callout)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .glassButton()
        .controlSize(.small)
    }
}
