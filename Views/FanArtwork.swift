import CoreGraphics

/// The fan shapes shared by the app icon, the fan cards, and the menu bar.
enum FanStyle: String, CaseIterable, Identifiable {
    /// Broad petals with soft tips.
    case round
    /// Straight edges and sharp corners.
    case angular
    /// Many thin, curved blades around a large hub, as in a MacBook.
    case apple
    /// Seven swept blades inside a thin shroud, like the app icon of macOS Tahoe.
    case tahoe

    var id: String { rawValue }

    /// The thin blades need fewer, thicker copies to stay readable in the menu bar.
    func bladeCount(small: Bool) -> Int {
        switch self {
        case .round: return 5
        case .angular: return small ? 5 : 6
        case .apple: return small ? 11 : 29
        case .tahoe: return 7
        }
    }

    /// Hub radius relative to the radius of the blades.
    var hubRatio: CGFloat {
        switch self {
        case .apple: return 0.36
        case .tahoe: return 0.27
        case .round, .angular: return 0.17
        }
    }

    /// Drawn with a ring around the blades, whose radius is then `bladeScale` of the fan's.
    var hasShroud: Bool { self == .tahoe }
    var bladeScale: CGFloat { hasShroud ? 0.74 : 1 }
}

enum FanArtwork {
    /// All blades around `center`, as one path. `rotation` is in radians. The shapes
    /// read as turning clockwise, so a spinning fan has to decrease the angle.
    static func blades(
        style: FanStyle,
        center: CGPoint,
        radius: CGFloat,
        count: Int,
        rotation: CGFloat = 0
    ) -> CGPath {
        let path = CGMutablePath()
        let pitch = 2 * CGFloat.pi / CGFloat(count)

        for index in 0..<count {
            let start = rotation + CGFloat(index) * pitch
            /// `distance` is relative to the radius, `angle` to the space of one blade.
            func point(_ distance: CGFloat, _ angle: CGFloat) -> CGPoint {
                CGPoint(
                    x: center.x + radius * distance * cos(start + angle * pitch),
                    y: center.y + radius * distance * sin(start + angle * pitch)
                )
            }

            switch style {
            case .round:
                addSmoothLoop(through: [
                    point(0.21, 0.10), point(0.46, -0.06), point(0.74, -0.02), point(0.94, 0.20),
                    point(0.98, 0.48), point(0.86, 0.72), point(0.62, 0.70), point(0.40, 0.58), point(0.21, 0.60)
                ], to: path)
            case .angular:
                path.addLines(between: [
                    point(0.23, 0.02), point(0.62, 0.0), point(0.98, 0.16), point(0.98, 0.70), point(0.58, 0.62), point(0.23, 0.62)
                ])
                path.closeSubpath()
            case .apple:
                // A constant sweep in radians keeps the curvature independent of the count.
                let sweep = 0.62 / pitch
                path.move(to: point(0.43, 0))
                path.addQuadCurve(to: point(0.98, sweep), control: point(0.78, sweep * 0.18))
                path.addLine(to: point(0.98, sweep + 0.42))
                path.addQuadCurve(to: point(0.43, 0.56), control: point(0.78, sweep * 0.18 + 0.56))
                path.closeSubpath()
            case .tahoe:
                // The outline of tools/icon/make.py, a little wider for small sizes: a narrow
                // root, a broad rounded tip and a sweep of 34°, sampled to stay smooth.
                let sweep = 0.593 / pitch, width = 0.30 / pitch
                let samples = 24
                var leading: [CGPoint] = [], trailing: [CGPoint] = []
                for step in 0...samples {
                    let t = CGFloat(step) / CGFloat(samples)
                    let distance = 0.24 + 0.76 * t
                    let centerline = sweep * pow(t, 1.25)
                    let half = width * (0.62 + 0.38 * t) * sqrt(max(0, 1 - pow(t, 4)))
                    leading.append(point(distance, centerline + half))
                    trailing.append(point(distance, centerline - half * 0.82))
                }
                path.addLines(between: leading + trailing.reversed())
                path.closeSubpath()
            }
        }
        return path
    }

    /// A closed Catmull–Rom curve.
    private static func addSmoothLoop(through points: [CGPoint], to path: CGMutablePath) {
        let count = points.count
        path.move(to: points[0])
        for index in 0..<count {
            let before = points[(index + count - 1) % count]
            let from = points[index]
            let to = points[(index + 1) % count]
            let after = points[(index + 2) % count]
            path.addCurve(
                to: to,
                control1: CGPoint(x: from.x + (to.x - before.x) / 6, y: from.y + (to.y - before.y) / 6),
                control2: CGPoint(x: to.x - (after.x - from.x) / 6, y: to.y - (after.y - from.y) / 6)
            )
        }
        path.closeSubpath()
    }

    static func circle(center: CGPoint, radius: CGFloat) -> CGPath {
        CGPath(
            ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2),
            transform: nil
        )
    }
}
