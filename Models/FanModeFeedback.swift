import Foundation

/// The requested mode is UI feedback only. Rules and sliders use confirmed readings.
struct FanModeFeedback: Equatable {
    static let empty = Self()
    private var requests: [Int: UUID] = [:]
    private var queued: [Int: Int] = [:]
    private var pending: [Int: Int] = [:]
    // The SMC can return the old mode briefly after the helper exits.
    private var awaitingRead: [Int: TimeInterval] = [:]
    private var lateModes: [Int: Int] = [:]
    var isSettling: Bool { !awaitingRead.isEmpty }
    private(set) var failed = Set<Int>()

    subscript(fan: Int) -> Int? { pending[fan] }

    mutating func begin(ids: [Int], mode: Int) -> UUID {
        let request = UUID()
        for id in ids {
            requests[id] = request
            queued[id] = mode
            pending[id] = mode
            awaitingRead[id] = nil
            lateModes[id] = nil
            failed.remove(id)
        }
        return request
    }

    // A profile handoff may delay multiple independent clicks. Take the newest
    // request per fan, without reissuing a write already sent to the helper.
    mutating func takeQueued() -> [(id: Int, mode: Int, request: UUID)] {
        defer { queued.removeAll() }
        return queued.keys.sorted().compactMap { id in
            guard let mode = queued[id], let request = requests[id] else { return nil }
            return (id, mode, request)
        }
    }

    mutating func completed(_ id: Int, request: UUID, success: Bool, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard requests[id] == request else { return }
        requests[id] = nil
        queued[id] = nil
        if success {
            awaitingRead[id] = now + 2
        } else {
            pending[id] = nil
            failed.insert(id)
        }
    }

    mutating func confirm(_ fans: [FanJSON], now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        func mode(_ id: Int) -> Int? {
            fans.first { $0.id == id }.map { $0.isManual ? 1 : 0 }
        }
        for (id, expected) in lateModes where mode(id) == expected {
            failed.remove(id)
            lateModes[id] = nil
        }
        for (id, deadline) in awaitingRead {
            if mode(id) != pending[id] {
                guard now >= deadline else { continue }
                failed.insert(id)
                lateModes[id] = pending[id]
            }
            pending[id] = nil
            awaitingRead[id] = nil
        }
    }
}

extension FanJSON {
    func fraction(forRPM rpm: Int) -> Double {
        guard maxSpeed > minSpeed else { return 0 }
        return min(1, max(0, (Double(rpm) - Double(minSpeed)) / Double(maxSpeed - minSpeed)))
    }

    func rpm(forFraction fraction: Double) -> Int {
        let bounded = fraction.isFinite ? min(1, max(0, fraction)) : 0
        return minSpeed + Int((Double(max(0, maxSpeed - minSpeed)) * bounded).rounded())
    }

    /// Do not switch automatic fans into manual mode just because linking was enabled.
    static func linkedTarget(_ fans: [FanJSON]) -> Double? {
        guard fans.count > 1, fans.allSatisfy(\.isManual) else { return nil }
        return fans.map { $0.fraction(forRPM: $0.targetSpeed) }.max()
    }

    /// Linking must not slow a faster fan during the transition from system control.
    static func linkedStart(_ fans: [FanJSON]) -> Double {
        fans.map { $0.fraction(forRPM: $0.currentSpeed) }.max() ?? 0
    }
}
