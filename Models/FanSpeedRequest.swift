import Foundation

/// Preserve the slider intent across a profile handoff, not a stale RPM reading.
struct FanSpeedRequest {
    private let selectedID: Int?
    private let fraction: Double
    let keepsManual: Bool

    init?(fanID: Int, fraction: Double, linked: Bool, authorized: Bool, fans: [FanJSON]) {
        guard authorized, fraction.isFinite, fans.contains(where: { $0.id == fanID }) else { return nil }
        selectedID = linked ? nil : fanID
        keepsManual = linked || fans.count == 1
        // Bound before multiplying so even a large finite input cannot overflow.
        let bounded = min(1, max(0, fraction))
        self.fraction = linked ? (bounded * 100).rounded() / 100 : bounded
    }

    func apply(to fans: [FanJSON], write: (Int, Int) -> Void) {
        for fan in fans where selectedID == nil || selectedID == fan.id {
            write(fan.id, fan.rpm(forFraction: fraction))
        }
    }
}
