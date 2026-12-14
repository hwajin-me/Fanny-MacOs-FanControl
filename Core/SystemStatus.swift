import Foundation

// Shared by the app, which reads sensors directly, and by the privileged helper, whose
// `get` command prints the same data as JSON.

struct FanJSON: Codable, Identifiable, Equatable {
    let id: Int
    let name: String
    let currentSpeed: Int
    let minSpeed: Int
    let maxSpeed: Int
    let targetSpeed: Int
    let mode: Int

    var isManual: Bool { mode == 1 }

    /// Current speed within the adjustable range, matching the percentages of rules.
    var speedPercent: Double {
        let range = Double(maxSpeed - minSpeed)
        guard range > 0 else { return 0 }
        return min(max(Double(currentSpeed - minSpeed) / range * 100, 0), 100)
    }

    /// Current speed relative to the fastest possible speed, from 0 to 1.
    var speedRatio: Double {
        min(max(Double(currentSpeed) / Double(max(maxSpeed, 1)), 0), 1)
    }
}

struct SystemStatusJSON: Codable {
    let fans: [FanJSON]
    let cpuTemp: Double?
    let gpuTemp: Double?
    let batteryTemp: Double?
}

enum SystemStatusReader {
    // Typical temperature sensors, with a comprehensive Intel / Apple Silicon fallback list.
    private static let cpuKeys = [
        "TC0P", "TC0D", "TC0F", "TC1C", "TCAD", "TCBD",
        "Tp09", "Tp0T", "Tp01", "Tp05", "Tp0D", "Tp0C", "Tp0g", "Tp0h", "Te0S"
    ]
    private static let gpuKeys = [
        "TG0D", "TG0H", "TG0P",
        "Tg05", "Tg0j", "Tg0g", "Tg01", "Tg0c"
    ]
    private static let batteryKeys = [
        "TB0T", "TB1T", "TB2T", "Tw0P", "Ts0P", "Th0H"
    ]

    /// Reading needs no special privileges. SMC serializes access to its connection. Returns nil when the SMC does not report a fan count.
    static func read(from smc: SMC) -> SystemStatusJSON? {
        guard let fanCount = smc.getValue("FNum") else { return nil }

        let fans = (0..<Int(fanCount)).map { index in
            FanJSON(
                id: index,
                name: smc.getStringValue("F\(index)ID") ?? "Fan \(index)",
                currentSpeed: Int(smc.getValue("F\(index)Ac") ?? 0),
                minSpeed: Int(smc.getValue("F\(index)Mn") ?? 0),
                maxSpeed: Int(smc.getValue("F\(index)Mx") ?? 0),
                targetSpeed: Int(smc.getValue("F\(index)Tg") ?? 0),
                mode: Int(smc.getValue(smc.fanModeKey(index)) ?? 0)
            )
        }

        // Ignore values outside a physically plausible die-temperature range. Some
        // Apple Silicon SMC keys temporarily report tiny non-zero values.
        func validTemperature(_ key: String) -> Double? {
            guard let value = smc.getValue(key), value >= 10, value <= 115 else { return nil }
            return value
        }

        return SystemStatusJSON(
            fans: fans,
            // CPU keys describe several plausible CPU-adjacent sensors. Using the
            // highest valid reading is conservative for thermal control and avoids
            // making the result depend on the first key that happens to respond.
            cpuTemp: cpuKeys.compactMap(validTemperature).max(),
            gpuTemp: gpuKeys.lazy.compactMap(validTemperature).first,
            batteryTemp: batteryKeys.lazy.compactMap(validTemperature).first
        )
    }
}
