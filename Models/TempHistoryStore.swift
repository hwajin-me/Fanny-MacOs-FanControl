import Foundation

final class TempHistoryStore {
    var tempHistory: [TempRecord] = []
    private var lastHistorySaveTime = Date()
    private var lastHistoryRecordTime: Date?
    private let historyRetentionInterval: TimeInterval = 24 * 60 * 60
    func temperatureBounds(for sensor: TriggerRule.SensorType) -> ClosedRange<Double> {
        switch sensor {
        case .cpu, .gpu:
            return 10.0...115.0
        case .battery:
            return 5.0...70.0
        }
    }

    func maximumTemperatureStep(for sensor: TriggerRule.SensorType) -> Double {
        switch sensor {
        case .cpu, .gpu:
            return 25.0
        case .battery:
            return 8.0
        }
    }

    func cleanHistory(_ records: [TempRecord]) -> [TempRecord] {
        var previousCPU: Double? = nil
        var previousGPU: Double? = nil
        var previousBattery: Double? = nil

        return records.map { record in
            let cpu = cleanHistoricalTemperature(record.cpu, previous: &previousCPU, sensor: .cpu)
            let gpu = cleanHistoricalTemperature(record.gpu, previous: &previousGPU, sensor: .gpu)
            let battery = cleanHistoricalTemperature(record.battery, previous: &previousBattery, sensor: .battery)
            let fanTargetPercent = record.fanTargetPercent.flatMap { candidate in
                candidate.isFinite && (0.0...100.0).contains(candidate) ? candidate : nil
            }
            return TempRecord(
                id: record.id,
                timestamp: record.timestamp,
                cpu: cpu,
                gpu: gpu,
                battery: battery,
                fanTargetPercent: fanTargetPercent
            )
        }
    }

    func cleanHistoricalTemperature(
        _ candidate: Double?,
        previous: inout Double?,
        sensor: TriggerRule.SensorType
    ) -> Double? {
        guard let candidate,
              candidate.isFinite,
              temperatureBounds(for: sensor).contains(candidate) else {
            return nil
        }
        if let previous,
           abs(candidate - previous) > maximumTemperatureStep(for: sensor) {
            return nil
        }
        previous = candidate
        return candidate
    }

    func recordHistoryIfNeeded(temperatures: [TriggerRule.SensorType: Double], fans: [FanJSON]) {
        let now = Date()
        
        // Ensure we have at least one valid reading
        guard !temperatures.isEmpty else { return }
        
        if let lastTime = lastHistoryRecordTime {
            // Only record every 30 seconds to avoid bloating
            guard now.timeIntervalSince(lastTime) >= 30.0 else { return }
        }
        
        let record = TempRecord(
            timestamp: now,
            cpu: temperatures[.cpu],
            gpu: temperatures[.gpu],
            battery: temperatures[.battery],
            fanTargetPercent: highestFanTargetPercent(fans: fans)
        )
        tempHistory.append(record)
        lastHistoryRecordTime = now
        
        pruneHistory()
        // A day of history is about 200 KB, and storing it rewrites the whole
        // preferences file. It is also stored when the app quits.
        if now.timeIntervalSince(lastHistorySaveTime) >= 10 * 60 {
            saveHistory()
        }
    }

    /// The history graph has one fan-target series. When fans differ, record the
    /// highest SMC target percentage so the trace remains conservative and useful
    /// for comparing thermal demand with the strongest commanded cooling response.
    func highestFanTargetPercent(fans: [FanJSON]) -> Double? {
        fans.compactMap { fan -> Double? in
            let range = fan.maxSpeed - fan.minSpeed
            guard range > 0 else { return nil }
            let percentage = 100.0 * Double(fan.targetSpeed - fan.minSpeed) / Double(range)
            return min(max(percentage, 0.0), 100.0)
        }
        .max()
    }
    
    func pruneHistory() {
        let cutoff = Date().addingTimeInterval(-historyRetentionInterval)
        tempHistory.removeAll { $0.timestamp < cutoff }
    }
    
    func saveHistory() {
        pruneHistory()
        lastHistorySaveTime = Date()
        if let encoded = try? JSONEncoder().encode(tempHistory) {
            UserDefaults.standard.set(encoded, forKey: "tempHistory")
        }
    }
    
    func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: "tempHistory"),
           let decoded = try? JSONDecoder().decode([TempRecord].self, from: data) {
            let cutoff = Date().addingTimeInterval(-historyRetentionInterval)
            self.tempHistory = cleanHistory(decoded).filter { $0.timestamp >= cutoff }
            self.lastHistoryRecordTime = self.tempHistory.last?.timestamp
        }
    }
}
