import Foundation
import CoreFoundation

/// The settings that all Macs of one user share, as a JSON document. Values that belong to
/// one Mac stay out: whether profile control is on, the pinned profile and the history.
struct SettingsSnapshot: Equatable {
    static let version = 1
    static let jsonKeys: Set<String> = ["fanProfiles"]
    /// The ranges that the settings page offers. Values outside of them could keep the fans
    /// from following the temperature.
    static let numberRanges: [String: ClosedRange<Double>] = [
        "maximumCommandRiseRatePercentPerSecond": 0.5...10, "maximumCommandFallRatePercentPerSecond": 0.5...10,
        "coolingTemperatureHysteresis": 0...5, "minimumCommandChangePercent": 1...5, "coolingConfirmationSeconds": 0...15
    ]
    static let textKeys: Set<String> = [
        "menuBarIcon", "fanStyle", "menuBarColor", "menuBarCustomColor", "menuBarSpeedFormat", "menuBarFanSource"
    ]
    static let flagKeys: Set<String> = [
        "menuBarAnimates", "menuBarAnimatesOnBattery", "menuBarShowsFanSpeed",
        "menuBarShowsCPUTemp", "menuBarShowsGPUTemp", "menuBarShowsBatteryTemp"
    ]
    static let keys = jsonKeys.union(numberRanges.keys).union(textKeys).union(flagKeys)

    enum Failure: Error { case unreadable, newerVersion }

    /// Property list values. `fanProfiles` is kept as a JSON value, since the encoded data of
    /// equal profiles can differ.
    private(set) var settings: [String: Any]

    static func == (left: Self, right: Self) -> Bool {
        NSDictionary(dictionary: left.settings).isEqual(to: right.settings)
    }

    init(defaults: UserDefaults) {
        settings = [:]
        for key in Self.keys {
            guard let value = defaults.object(forKey: key) else { continue }
            if Self.jsonKeys.contains(key) {
                settings[key] = (value as? Data).flatMap { try? JSONSerialization.jsonObject(with: $0) }
            } else if let range = Self.numberRanges[key] {
                settings[key] = (value as? Double).map { Self.clamp($0, to: range) }
            } else {
                settings[key] = value
            }
        }
    }

    /// Reads a shared document. It may come from another version or have been edited, so
    /// values that do not fit are refused before they can reach the fan rules.
    static func decode(_ data: Data) throws -> (snapshot: Self, modified: Date) {
        guard let document = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let versionNumber = document["version"] as? NSNumber,
              CFGetTypeID(versionNumber) != CFBooleanGetTypeID(),
              let version = document["version"] as? Int, version >= 1,
              let modifiedNumber = document["modified"] as? NSNumber,
              CFGetTypeID(modifiedNumber) != CFBooleanGetTypeID(),
              let modified = document["modified"] as? Double, modified.isFinite,
              let values = document["settings"] as? [String: Any] else { throw Failure.unreadable }
        guard version <= Self.version else { throw Failure.newerVersion }
        var snapshot = Self(settings: [:])
        for (key, value) in values where keys.contains(key) {
            if let range = numberRanges[key] {
                guard let raw = value as? NSNumber, CFGetTypeID(raw) != CFBooleanGetTypeID(),
                      let number = value as? Double, number.isFinite else { throw Failure.unreadable }
                snapshot.settings[key] = clamp(number, to: range)
                continue
            }
            let isValid: Bool
            switch key {
            case _ where jsonKeys.contains(key): isValid = containsDefaultProfile(value)
            case _ where flagKeys.contains(key):
                isValid = (value as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() } ?? false
            default: isValid = value is String
            }
            guard isValid else { throw Failure.unreadable }
            snapshot.settings[key] = value
        }
        return (snapshot, Date(timeIntervalSince1970: modified))
    }

    private init(settings: [String: Any]) { self.settings = settings }

    static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        value.isFinite ? min(max(value, range.lowerBound), range.upperBound) : range.lowerBound
    }

    /// Every stored list has the default profile. Without it the list is damaged, and loading
    /// it would replace the profiles of this Mac with the standard ones.
    private static func containsDefaultProfile(_ value: Any) -> Bool {
        guard value is [Any], let data = try? JSONSerialization.data(withJSONObject: value),
              let profiles = try? JSONDecoder().decode([Lossy<FanProfile>].self, from: data) else { return false }
        return profiles.contains { $0.value?.isDefault == true }
    }

    func encode(modified: Date) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: [
                "version": Self.version, "modified": modified.timeIntervalSince1970, "settings": settings
            ] as [String: Any],
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    func apply(to defaults: UserDefaults) {
        for key in Self.keys {
            switch settings[key] {
            case nil: defaults.removeObject(forKey: key)
            case let value? where Self.jsonKeys.contains(key):
                if let data = try? JSONSerialization.data(withJSONObject: value) { defaults.set(data, forKey: key) }
            case let value?: defaults.set(value, forKey: key)
            }
        }
    }

    enum Action: Equatable { case nothing, upload, apply }

    /// Compares both sides with the state after the last synchronization. If both changed,
    /// the later change wins.
    static func action(
        local: Self, localChange: Date?, remote: Self?, remoteChange: Date?, base: Self?
    ) -> Action {
        guard let remote else { return .upload }
        if local == remote { return .nothing }
        if local == base { return .apply }
        if remote == base { return .upload }
        return (localChange ?? .distantPast) > (remoteChange ?? .distantPast) ? .upload : .apply
    }
}
