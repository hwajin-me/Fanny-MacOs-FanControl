import SwiftUI

/// A stationary symbol and a native level indicator. RPM is announced by the row.
struct FanGauge: View, Equatable {
    let percent: Int

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "fanblades")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
            Gauge(value: Double(percent), in: 0...100) { Text("RPM") }
                .gaugeStyle(.linearCapacity)
                .labelsHidden()
                .controlSize(.small)
                .tint(.accentColor)
        }
        .frame(width: 54)
        .transaction { $0.animation = nil }
        .accessibilityHidden(true)
    }
}
