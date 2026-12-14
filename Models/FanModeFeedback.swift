import Foundation

/// The requested mode is UI feedback only. Rules and sliders use confirmed readings.
struct FanModeFeedback: Equatable {
    static let empty = Self()
    private var requests: [Int: UUID] = [:]
    private var queued: [Int: Int] = [:]
    private var pending: [Int: Int] = [:]
    private var awaitingRead = Set<Int>()
    private(set) var failed = Set<Int>()

    subscript(fan: Int) -> Int? { pending[fan] }

    mutating func begin(ids: [Int], mode: Int) -> UUID {
        let request = UUID()
        for id in ids {
            requests[id] = request
            queued[id] = mode
            pending[id] = mode
            awaitingRead.remove(id)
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

    mutating func completed(_ id: Int, request: UUID, success: Bool) {
        guard requests[id] == request else { return }
        requests[id] = nil
        queued[id] = nil
        if success {
            awaitingRead.insert(id)
        } else {
            pending[id] = nil
            failed.insert(id)
        }
    }

    mutating func confirm(_ fans: [FanJSON]) {
        for id in awaitingRead {
            let actual = fans.first { $0.id == id }.map { $0.isManual ? 1 : 0 }
            if actual != pending[id] { failed.insert(id) }
            pending[id] = nil
        }
        awaitingRead.removeAll()
    }
}
