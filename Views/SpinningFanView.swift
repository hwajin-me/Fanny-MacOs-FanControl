import AppKit
import Combine
import QuartzCore
import SwiftUI

// MARK: - Hardware-composited fan indicator
//
// The blades are created once as Core Animation layers. Their rotation is then
// performed by the window server rather than by asking SwiftUI to redraw a
// Canvas on every display refresh.
struct SpinningFanView: NSViewRepresentable {
    let currentSpeed: Double
    let maxSpeed: Double
    let style: FanStyle

    func makeNSView(context: Context) -> FanAnimationView {
        FanAnimationView(currentSpeed: currentSpeed, maxSpeed: maxSpeed, style: style)
    }

    func updateNSView(_ view: FanAnimationView, context: Context) {
        view.style = style
        view.update(currentSpeed: currentSpeed, maxSpeed: maxSpeed)
    }
}

final class FanAnimationView: NSView {
    private let trackLayer = CAShapeLayer()
    private let speedLayer = CAShapeLayer()
    private let fanLayer = CALayer()
    private let bladeGradientLayer = CAGradientLayer()
    private let bladeMaskLayer = CAShapeLayer()
    private let hubLayer = CAShapeLayer()

    private var currentSpeed: Double
    private var maxSpeed: Double
    /// Turns per second of the running animation, or 0 while the fan stands still.
    private var rotationRate = 0.0
    private var isScreenAsleep = false
    var style: FanStyle {
        didSet {
            if style != oldValue { updatePaths(in: bounds) }
        }
    }
    private var subscriptions: Set<AnyCancellable> = []

    init(currentSpeed: Double, maxSpeed: Double, style: FanStyle) {
        self.style = style
        self.currentSpeed = currentSpeed
        self.maxSpeed = maxSpeed
        super.init(frame: CGRect(x: 0, y: 0, width: 80, height: 80))

        wantsLayer = true
        layer = CALayer()
        layer?.backgroundColor = NSColor.clear.cgColor
        buildLayers()
        observeVisibility()
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 80, height: 80)
    }

    override func layout() {
        super.layout()
        let drawingBounds = CGRect(origin: .zero, size: bounds.size)
        let center = CGPoint(x: drawingBounds.midX, y: drawingBounds.midY)
        withoutImplicitAnimations {
            // `frame` must not be set here: for a rotated layer it is the box around the
            // turned square, so setting it would resize and shift the blades.
            for layer in [trackLayer, speedLayer, fanLayer, bladeGradientLayer, bladeMaskLayer, hubLayer] {
                layer.bounds = drawingBounds
                layer.position = center
            }
            updatePaths(in: drawingBounds)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateBackingScale()
        // Core Animation drops running animations when a layer leaves its window.
        updateRotation(restart: true)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateBackingScale()
    }

    private func updateBackingScale() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        [trackLayer, speedLayer, fanLayer, bladeGradientLayer, bladeMaskLayer, hubLayer].forEach {
            $0.contentsScale = scale
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    func update(currentSpeed: Double, maxSpeed: Double) {
        let hasSpeedChange = abs(self.currentSpeed - currentSpeed) >= 1
            || abs(self.maxSpeed - maxSpeed) >= 1
        self.currentSpeed = currentSpeed
        self.maxSpeed = maxSpeed

        guard hasSpeedChange else { return }
        updateColors()
        updateRotation()
    }

    private func buildLayers() {
        guard let rootLayer = layer else { return }

        for ring in [trackLayer, speedLayer] {
            ring.fillColor = NSColor.clear.cgColor
            ring.lineCap = .round
            rootLayer.addSublayer(ring)
        }

        bladeGradientLayer.type = .radial
        bladeGradientLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        bladeGradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        bladeGradientLayer.locations = [0.15, 1.0]
        bladeGradientLayer.mask = bladeMaskLayer
        fanLayer.addSublayer(bladeGradientLayer)
        rootLayer.addSublayer(fanLayer)
        rootLayer.addSublayer(hubLayer)

        updateColors()
    }

    private func updatePaths(in bounds: CGRect) {
        guard !bounds.isEmpty else { return }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = min(bounds.width, bounds.height) / 2
        let lineWidth = max(radius * 0.07, 2)

        // Speed gauge: a 270° arc, open at the bottom, filled clockwise.
        let gauge = CGMutablePath()
        gauge.addArc(
            center: center,
            radius: radius - lineWidth / 2,
            startAngle: -.pi * 0.75,
            endAngle: -.pi * 0.25,
            clockwise: true
        )
        for ring in [trackLayer, speedLayer] {
            ring.path = gauge
            ring.lineWidth = lineWidth
        }

        bladeMaskLayer.path = FanArtwork.blades(
            style: style,
            center: center,
            radius: radius * 0.8,
            count: style.bladeCount(small: false)
        )
        hubLayer.path = FanArtwork.circle(center: center, radius: radius * 0.8 * style.hubRatio)
        hubLayer.lineWidth = max(radius * 0.03, 1)
    }

    private var speedRatio: Double {
        (currentSpeed / max(maxSpeed, 1)).clamped(to: 0...1)
    }

    private func updateColors() {
        // Layer colours are fixed values, so dynamic system colours have to be
        // resolved again for the appearance the view is shown in.
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let tint = FanPalette.color(forSpeedRatio: speedRatio)
            let isStopped = currentSpeed < 1
            let blade = isStopped ? NSColor.tertiaryLabelColor : NSColor.secondaryLabelColor
            let highContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            CATransaction.begin()
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                CATransaction.setDisableActions(true)
            } else {
                CATransaction.setAnimationDuration(0.6)
            }
            trackLayer.strokeColor = (highContrast ? NSColor.tertiaryLabelColor : NSColor.quaternaryLabelColor).cgColor
            speedLayer.strokeColor = tint.cgColor
            speedLayer.strokeEnd = speedRatio
            speedLayer.isHidden = isStopped
            bladeGradientLayer.colors = [
                blade.withAlphaComponent(blade.alphaComponent * 0.45).cgColor,
                blade.cgColor
            ]
            hubLayer.fillColor = blade.withAlphaComponent(blade.alphaComponent * 0.8).cgColor
            hubLayer.strokeColor = NSColor.controlBackgroundColor.cgColor
            CATransaction.commit()
        }
    }

    /// Nothing turns while nobody can see it: the window may be closed, minimised or
    /// covered, or the app may be in the background.
    private var isAnimationAllowed: Bool {
        NSApp.isActive
            && !isScreenAsleep
            && window?.occlusionState.contains(.visible) == true
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Starts, changes or stops the rotation, continuing from the angle now on screen.
    private func updateRotation(restart: Bool = false) {
        // The real fan can turn thousands of times per minute. Map its speed through
        // a concave response curve: zero RPM remains motionless, while low RPM values
        // are still visible and the top of the physical range does not become a blur.
        let rate = isAnimationAllowed ? 1.6 * pow(speedRatio, 0.55) : 0

        // The measured speed varies by a few RPM all the time. Restarting the animation
        // for a difference that cannot be seen would only make it stutter.
        let startsOrStops = (rate == 0) != (rotationRate == 0)
        guard restart || startsOrStops || abs(rate - rotationRate) > 0.02 else { return }
        rotationRate = rate

        let angleKey = "transform.rotation.z"
        let shownLayer = fanLayer.animation(forKey: "fanRotation") == nil ? nil : fanLayer.presentation()
        let angle = (shownLayer ?? fanLayer).value(forKeyPath: angleKey) as? CGFloat ?? 0

        withoutImplicitAnimations {
            fanLayer.removeAnimation(forKey: "fanRotation")
            fanLayer.setValue(angle, forKeyPath: angleKey)
        }

        // A stopped physical fan must be represented by a stopped indicator.
        guard rate > 0 else { return }

        let rotation = CABasicAnimation(keyPath: angleKey)
        rotation.fromValue = angle
        rotation.toValue = angle - .pi * 2
        rotation.duration = 1 / rate
        rotation.repeatCount = .infinity
        rotation.timingFunction = CAMediaTimingFunction(name: .linear)
        fanLayer.add(rotation, forKey: "fanRotation")
    }

    private func withoutImplicitAnimations(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }

    private func observeVisibility() {
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        Publishers.MergeMany(
            center.publisher(for: NSApplication.didResignActiveNotification),
            center.publisher(for: NSApplication.didBecomeActiveNotification),
            center.publisher(for: NSWindow.didChangeOcclusionStateNotification)
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _ in self?.updateRotation() }
        .store(in: &subscriptions)

        workspace.publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateColors()
                self?.updateRotation()
            }
            .store(in: &subscriptions)

        for (name, asleep) in [
            (NSWorkspace.screensDidSleepNotification, true),
            (NSWorkspace.screensDidWakeNotification, false)
        ] {
            workspace.publisher(for: name)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    self?.isScreenAsleep = asleep
                    self?.updateRotation()
                }
                .store(in: &subscriptions)
        }
    }
}
