import SwiftUI

/// The blades are static. Only the arc follows the measured RPM.
struct FanGauge: View, Equatable {
    let style: FanStyle
    let percent: Int

    var body: some View {
        ZStack {
            Circle().stroke(.secondary.opacity(0.16), lineWidth: 5)
            Circle()
                .trim(from: 0, to: CGFloat(percent) / 100)
                .stroke(Color(nsColor: FanPalette.color(forSpeedRatio: Double(percent) / 100)),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            StaticBlades(style: style).equatable()
        }
        .frame(width: 80, height: 80)
        .accessibilityHidden(true)
    }

    private struct StaticBlades: View, Equatable {
        let style: FanStyle

        var body: some View {
            let center = CGPoint(x: 32, y: 32)
            ZStack {
                Path(FanArtwork.blades(style: style, center: center, radius: 31,
                                       count: style.bladeCount(small: false)))
                Path(FanArtwork.circle(center: center, radius: 31 * style.hubRatio))
            }
            .foregroundStyle(.secondary)
            .frame(width: 64, height: 64)
        }
    }
}
