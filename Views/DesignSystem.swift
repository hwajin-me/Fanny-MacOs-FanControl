import SwiftUI

// MARK: - Colours

enum FanPalette {
    static func color(forSpeedRatio ratio: Double) -> Color {
        if ratio > 0.75 { return .orange }
        if ratio > 0.4 { return .teal }
        return .blue
    }

    static func color(forTemperature temperature: Double) -> Color {
        if temperature >= 85 { return .red }
        if temperature >= 75 { return .orange }
        if temperature >= 60 { return .yellow }
        return .green
    }
}

extension TriggerRule.SensorType {
    var displayName: String { L10n.text(rawValue) }

    var color: Color {
        switch self {
        case .cpu: return .orange
        case .gpu: return .purple
        case .battery: return .green
        }
    }

    var icon: String {
        switch self {
        case .cpu: return "cpu"
        case .gpu: return "gauge.with.needle"
        case .battery: return "battery.100.bolt"
        }
    }
}

extension FanProfile {
    var displayName: String {
        // The default profile cannot be renamed, so its name follows the app language.
        if isDefault { return L10n.text("Default") }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? L10n.text("Untitled profile") : trimmed
    }
}

// MARK: - Liquid Glass
//
// Glass is reserved for the layer that floats above content: the sidebar, the toolbar,
// the status bar and buttons. Cards that scroll use a flat fill, which keeps charts and
// numbers legible and never stacks glass on glass. macOS 13–15 get system materials.

private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color(nsColor: .windowBackgroundColor), in: shape)
                .overlay(shape.stroke(Color.primary.opacity(contrast == .increased ? 0.45 : 0.16), lineWidth: 1))
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay(shape.stroke(Color.primary.opacity(contrast == .increased ? 0.35 : 0.08), lineWidth: 1))
        }
    }
}

private struct CardSurface: ViewModifier {
    let padding: CGFloat
    let highlight: Color?
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The same tint as a grouped form, so that cards match the settings pages.
            .background(Color.primary.opacity(contrast == .increased ? 0.08 : 0.045), in: shape)
            .overlay {
                if let highlight {
                    shape.strokeBorder(highlight, lineWidth: 1.5)
                } else if contrast == .increased {
                    shape.strokeBorder(Color.primary.opacity(0.3), lineWidth: 1)
                }
            }
    }
}

private struct GlassButton: ViewModifier {
    let prominent: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.glass)
            }
        } else if prominent {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

extension View {
    func glassSurface<S: Shape>(in shape: S) -> some View {
        modifier(GlassSurface(shape: shape))
    }

    func glassButton(prominent: Bool = false) -> some View {
        modifier(GlassButton(prominent: prominent))
    }

    /// Flat content card.
    func card(padding: CGFloat = 16, highlight: Color? = nil) -> some View {
        modifier(CardSurface(padding: padding, highlight: highlight))
    }
}

/// Lets neighbouring glass elements blend and share one backdrop where supported.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
