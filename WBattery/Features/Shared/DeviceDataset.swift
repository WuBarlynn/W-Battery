import Foundation
import SwiftUI
import WBatteryShared

struct DatedValue: Identifiable, Hashable {
    var id: String { "\(date.timeIntervalSince1970)-\(label)" }
    var date: Date
    var value: Double
    var label: String = ""
}

struct NamedValue: Identifiable, Hashable {
    var id: String { name }
    var name: String
    var value: Double
    var tint: Color = PulsePalette.cyan
}

struct DeviceDataset {
    var deviceKind: DeviceKind
    var records: [BatteryRecord]
    var points: [StabilityPoint]
    var stability: StabilityAnalysisReport
    var latest: BatteryRecord?

    init(deviceKind: DeviceKind, records: [BatteryRecord]) {
        self.deviceKind = deviceKind
        let sorted = records
            .filter { $0.deviceKind == deviceKind }
            .sorted { $0.analysisDate < $1.analysisDate }
        self.records = sorted
        self.points = sorted.map { $0.stabilityPoint }
        self.stability = StabilityAnalyzer.analyze(points: points, referenceDate: Date())
        self.latest = sorted.last
    }

    func filtered(range: TrendRange) -> [BatteryRecord] {
        guard let latest = records.last else { return [] }
        guard let start = range.startDate(relativeTo: latest.analysisDate) else { return records }
        return records.filter { $0.analysisDate >= start }
    }

    var previous: BatteryRecord? {
        guard records.count >= 2 else { return nil }
        return records[records.count - 2]
    }

    var healthDelta: Double? {
        guard let latest = latest?.resolvedHealthPercentage,
              let previous = previous?.resolvedHealthPercentage else { return nil }
        return latest - previous
    }
}

struct GapComputation {
    var report: GapReport

    init(records: [BatteryRecord]) {
        var calendar = Calendar.current
        calendar.timeZone = .current
        let iphoneDates = records.filter { $0.deviceKind == .iphone }.map { $0.analysisDate }
        let watchDates = records.filter { $0.deviceKind == .watch }.map { $0.analysisDate }
        self.report = DataGapDetector.evaluate(
            iphoneDates: iphoneDates,
            watchDates: watchDates,
            referenceDate: Date(),
            calendar: calendar
        )
    }
}

extension Double {
    var clampedHealthFraction: Double {
        min(max(self / 100.0, 0), 1)
    }
}

enum DeviceProfileCatalog {
    static func designCapacity(for device: DeviceKind, records: [BatteryRecord]) -> Double? {
        records
            .filter { $0.deviceKind == device }
            .sorted { $0.analysisDate > $1.analysisDate }
            .compactMap { $0.effectiveDesignCapacity }
            .first
    }

    static func modelName(for device: DeviceKind, records: [BatteryRecord]) -> String {
        let latest = records
            .filter { $0.deviceKind == device }
            .sorted { $0.analysisDate > $1.analysisDate }
            .first
        let name = latest?.deviceModelName
            ?? BatteryCapacityCatalog.displayName(
                hardwareIdentifier: latest?.hardwareIdentifier,
                modelName: nil,
                deviceKind: device
            )
            ?? device.displayName
        if device == .watch, name.hasPrefix("iPhone") {
            return "配对手机 · \(name)"
        }
        return name
    }
}
