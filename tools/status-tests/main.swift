// Pure status and history checks; no SMC connection is opened.
// swiftc tools/status-tests/main.swift Core/SMC.swift Core/SystemStatus.swift Models/TempHistoryStore.swift Models/TempRecord.swift Models/TriggerRule.swift -o .build/status-tests
import Foundation

var failures = 0
func check(_ condition: Bool, _ name: String) {
    print(condition ? "ok   \(name)" : "FAIL \(name)")
    if !condition { failures += 1 }
}
check(SystemStatusReader.fanMode(index: 0, mode: nil, forcedMask: 1) == 1, "Intel mask reports abandoned manual control")
check(SystemStatusReader.fanMode(index: 1, mode: nil, forcedMask: 1) == 0, "Intel mask preserves independent fans")
check(SystemStatusReader.fanMode(index: 0, mode: 0, forcedMask: 1) == 1, "forced mask wins over automatic mode key")
check(SystemStatusReader.fanMode(index: 0, mode: 3, forcedMask: nil) == 3, "Apple Silicon automatic mode is preserved")
check(SystemStatusReader.fanMode(index: 0, mode: .nan, forcedMask: .infinity) == 0, "invalid mode does not trap")
check(SystemStatusReader.rpm(.nan) == nil && SystemStatusReader.rpm(.infinity) == nil, "nonfinite RPM does not trap")
check(SystemStatusReader.rpm(-1) == nil && SystemStatusReader.rpm(1e30) == nil, "invalid RPM is rejected")
check(SystemStatusReader.rpm(2500.5) == 2500 && SystemStatusReader.rpm(0) == 0, "valid RPM is decoded")
check(SystemStatusReader.count(0) == 0 && SystemStatusReader.count(nil) == nil &&
      SystemStatusReader.count(1.5) == nil && SystemStatusReader.count(.nan) == nil &&
      SystemStatusReader.count(2) == 2, "zero fans is distinct from unreadable fan count")
let store = TempHistoryStore()
let records = [50.0, 90, 91, 92].enumerated().map { index, temperature in
    TempRecord(timestamp: Date(timeIntervalSince1970: Double(index) * 30), cpu: temperature, gpu: nil, battery: nil)
}
check(store.cleanHistory(records).compactMap(\.cpu) == [50, 90, 91, 92], "history preserves sustained heating between samples")
let invalid = TempRecord(cpu: .nan, gpu: 200, battery: 90, fanTargetPercent: .infinity)
let cleaned = store.cleanHistory([invalid])[0]
check(cleaned.cpu == nil && cleaned.gpu == nil && cleaned.battery == nil && cleaned.fanTargetPercent == nil, "history rejects implausible values")
print(failures == 0 ? "All checks passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
