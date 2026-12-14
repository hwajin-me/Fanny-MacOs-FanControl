import Foundation
import Combine

enum DashboardTests {
    private final class Actions: DashboardFanActions {
        func changeFanMode(fanId: Int, mode: Int) { preconditionFailure("No hardware writes") }
        func changeFanSpeed(fanId: Int, fraction: Double) { preconditionFailure("No hardware writes") }
    }

    @MainActor static func run() {
        let actions = Actions()
        func panel(_ rpm: Int, target: Int = 4000, mode: Int = 1, authorized: Bool = true,
                   feedback: FanModeFeedback = .empty) -> FanControlRow {
            let reading = FanJSON(id: 0, name: "Fan 0", currentSpeed: rpm, minSpeed: 1200,
                                  maxSpeed: 6000, targetSpeed: target, mode: mode)
            return FanControlRow(fan: reading, actions: actions, authorized: authorized,
                                 profileRunning: false, feedback: feedback)
        }
        let base = panel(3000)
        for rpm in 3001...4000 {
            let next = panel(rpm)
            precondition(base != next && base.controls == next.controls)
        }
        var pending = FanModeFeedback.empty
        _ = pending.begin(ids: [0], mode: 0)
        precondition(base.controls != panel(3000, target: 4100).controls)
        precondition(base.controls != panel(3000, mode: 0).controls)
        precondition(base.controls != panel(3000, authorized: false).controls)
        precondition(base.controls != panel(3000, feedback: pending).controls)
        print("ok   1000 RPM-only changes keep controls equal; target, mode, permission and pending changes invalidate them")
        func fan(_ id: Int, mode: Int) -> FanJSON {
            FanJSON(id: id, name: "Fan", currentSpeed: 3000, minSpeed: 1000,
                    maxSpeed: 6000, targetSpeed: 3000, mode: mode)
        }
        let dashboard = FanViewModel.DashboardReadings()
        let start = Date(timeIntervalSince1970: Double(dashboard.timeBucket) * 30)
        var changes = 0
        let subscription = dashboard.objectWillChange.sink { changes += 1 }
        for count in [0, 1, 2, 4, 8] {
            let fans = (0..<count).map { fan($0, mode: 0) }
            dashboard.update(.init(fans: fans, availability: fans.isEmpty ? .fanless : .available,
                                   temperatures: [.cpu: 42]), records: [], now: start)
            precondition(dashboard.fans.count == count && dashboard.sensors == [.cpu])
        }
        changes = 0
        for i in 0..<1000 {
            dashboard.update(.init(fans: dashboard.fans, availability: .available,
                                   temperatures: [.cpu: Double(i % 100)]), records: [], now: start)
        }
        precondition(changes == 0)
        dashboard.update(.init(fans: dashboard.fans, availability: .available,
                               temperatures: [.cpu: 99]), records: [], now: start.addingTimeInterval(60))
        precondition(changes == 1)
        var panelChanges = 0
        let panelSubscription = dashboard.panel.objectWillChange.sink { panelChanges += 1 }
        changes = 0
        for rpm in 3001...4000 {
            dashboard.update(.init(fans: [panel(rpm).fan], availability: .available,
                                   temperatures: [.cpu: 99]), records: [], now: start.addingTimeInterval(60))
        }
        precondition(changes == 0 && panelChanges == 1000)
        print("ok   1000 RPM updates reach only the fan panel, zero dashboard publications")
        panelSubscription.cancel()
        subscription.cancel()
        print("ok   0/1/2/4/8 fans, 1000 temperature changes without fan grid publications")
        for (old, maximum) in [(1522, 5348), (1643, 5776)] {
            let auto = FanJSON(id: 0, name: "Fan", currentSpeed: old, minSpeed: 1499,
                               maxSpeed: maximum, targetSpeed: old, mode: 0)
            let manual = FanJSON(id: 0, name: "Fan", currentSpeed: old, minSpeed: 1499,
                                 maxSpeed: maximum, targetSpeed: maximum, mode: 1)
            precondition(FanControlRow.displayTarget(auto, drag: nil) == Double(old))
            precondition(FanControlRow.displayTarget(manual, drag: nil) == Double(maximum))
            precondition(FanControlRow.displayTarget(manual, drag: 3050) == 3050)
            precondition(FanControlRow.displayTarget(manual, drag: nil) == Double(maximum))
        }
        print("ok   manual target follows device on mode change and after drag")
        var feedback = FanModeFeedback()
        let older = feedback.begin(ids: [1], mode: 1)
        let independent = feedback.begin(ids: [0], mode: 0)
        let queued = feedback.takeQueued()
        precondition(queued.map(\.request) == [independent, older] && feedback.takeQueued().isEmpty)
        feedback.completed(0, request: independent, success: true)
        feedback.confirm([fan(0, mode: 0)])
        precondition(feedback[0] == nil && feedback[1] == 1)
        let first = feedback.begin(ids: [0, 1], mode: 1)
        feedback.confirm([fan(0, mode: 0)])
        precondition(feedback[0] == 1 && feedback[1] == 1)
        feedback.completed(0, request: first, success: true)
        feedback.confirm([fan(0, mode: 1)])
        precondition(feedback[0] == nil && feedback[1] == 1 && feedback.failed.isEmpty)
        let next = feedback.begin(ids: [0, 1], mode: 0)
        feedback.completed(1, request: first, success: false)
        precondition(feedback[1] == 0 && feedback.failed.isEmpty)
        feedback.completed(0, request: next, success: true)
        feedback.completed(1, request: next, success: false)
        feedback.confirm([fan(0, mode: 3)])
        precondition(feedback[0] == nil && feedback[1] == nil && feedback.failed == [1])
        let mismatch = feedback.begin(ids: [0, 1], mode: 1)
        for id in 0...1 { feedback.completed(id, request: mismatch, success: true, now: 10) }
        feedback.confirm([fan(0, mode: 0)], now: 10.1)
        precondition(feedback.failed.isEmpty && feedback.isSettling && feedback[0] == 1)
        feedback.confirm([fan(0, mode: 1)], now: 11)
        precondition(feedback.failed.isEmpty && feedback[0] == nil && feedback[1] == 1)
        feedback.confirm([fan(0, mode: 1)], now: 12.1)
        precondition(feedback.failed == [1] && !feedback.isSettling)
        feedback.confirm([fan(1, mode: 1)], now: 13)
        precondition(feedback.failed.isEmpty)
        let left = FanJSON(id: 0, name: "L", currentSpeed: 2500, minSpeed: 1499, maxSpeed: 5348, targetSpeed: 0, mode: 0)
        let right = FanJSON(id: 1, name: "R", currentSpeed: 4000, minSpeed: 1499, maxSpeed: 5776, targetSpeed: 0, mode: 0)
        precondition(FanJSON.linkedTarget([left, right]) == nil)
        precondition(FanJSON.linkedTarget([left, fan(1, mode: 1)]) == nil)
        precondition(FanJSON.linkedTarget([fan(0, mode: 1), fan(1, mode: 1)]) == 0.4)
        let startFraction = FanJSON.linkedStart([left, right])
        for f in [left, right] {
            precondition(f.rpm(forFraction: startFraction) >= f.currentSpeed)
            precondition(f.rpm(forFraction: 0) == f.minSpeed && f.rpm(forFraction: 1) == f.maxSpeed)
            for percent in 0...100 {
                let fraction = Double(percent) / 100
                precondition(Int((100 * f.fraction(forRPM: f.rpm(forFraction: fraction))).rounded()) == percent)
            }
        }
        precondition(left.rpm(forFraction: 0.5) == 3424 && right.rpm(forFraction: 0.5) == 3638)
        print("ok   linked fan percentage for 0...100 and delayed mode readback")
        print("ok   linked mode feedback, stale completion, failure, missing fan and readback mismatch")

        typealias Cache = TempHistoryChartView.HistoryCache
        let cursor = TempHistoryChartView.Cursor()
        var moves = 0
        let cursorSubscription = cursor.objectWillChange.sink { moves += 1 }
        let stamp = Date()
        for _ in 0..<1000 { cursor.move(to: stamp) }
        cursor.move(to: nil)
        precondition(moves == 2)
        cursorSubscription.cancel()
        print("ok   repeated pointer events on the same sample do not invalidate the cursor")
        let cache = Cache()
        let now = Date()
        let series: [TempHistoryChartView.ChartSeries] = [.sensor(.cpu), .sensor(.gpu), .sensor(.battery), .fanTarget]
        var records = [TempRecord]()
        for i in 0..<2880 {
            let time = now.addingTimeInterval(Double(i - 2879) * 30)
            records.append(TempRecord(timestamp: time, cpu: i == 451 ? 114 : Double(42 + i % 30),
                gpu: 50, battery: i == 123 ? 9 : 33, fanTargetPercent: i == 111 ? 100 : 20))
        }
        cache.prepare(records, series: series, duration: 86400, now: now)
        for kind in series {
            let raw = cache.points[kind]!, marks = cache.marks[kind]!
            precondition(marks.count <= 480 && raw.count == 2880)
            precondition(raw.first?.id == marks.first?.id && raw.last?.id == marks.last?.id)
            precondition(raw.map(\.value).min() == marks.map(\.value).min())
            precondition(raw.map(\.value).max() == marks.map(\.value).max())
            precondition(zip(marks, marks.dropFirst()).allSatisfy { $0.time < $1.time })
        }
        let points = cache.points[.sensor(.cpu)]!
        let queries = (0..<200).map { now.addingTimeInterval(Double(-$0 * 431)) }
        func measure(_ binary: Bool) -> ([Date], Double) {
            let start = ProcessInfo.processInfo.systemUptime
            let times = queries.map { date in
                if binary { return Cache.nearest(points, to: date)!.time }
                return points.min {
                    abs($0.time.timeIntervalSince(date)) < abs($1.time.timeIntervalSince(date))
                }!.time
            }
            return (times, (ProcessInfo.processInfo.systemUptime - start) * 1000)
        }
        let linear = measure(false), indexed = measure(true)
        precondition(linear.0 == indexed.0)
        print("ok   24h chart: 11520 points ->", cache.marks.values.reduce(0) { $0 + $1.count }, "marks, 200 lookups ms:", linear.1, indexed.1)
        cache.prepare(records, series: [.fanTarget], duration: 1800, now: now)
        precondition(cache.points.count == 1 && cache.points[.fanTarget]?.count == 61)
        cache.prepare([], series: series, duration: 1800, now: now)
        precondition(cache.points.isEmpty && cache.marks.isEmpty)
        print("ok   history window, series and empty state invalidate the cache")
    }
}
