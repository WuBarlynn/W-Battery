import Foundation

public struct DeviceGapStatus: Sendable, Hashable, Identifiable {
    public var id: DeviceKind { deviceKind }
    public var deviceKind: DeviceKind
    public var lastRecordDate: Date?
    public var daysSinceLast: Int?
    public var severity: GapSeverity
    public var recordCount: Int

    public init(
        deviceKind: DeviceKind,
        lastRecordDate: Date?,
        daysSinceLast: Int?,
        severity: GapSeverity,
        recordCount: Int
    ) {
        self.deviceKind = deviceKind
        self.lastRecordDate = lastRecordDate
        self.daysSinceLast = daysSinceLast
        self.severity = severity
        self.recordCount = recordCount
    }
}

public struct SequenceGap: Sendable, Hashable, Identifiable {
    public var id: String { "\(deviceKind.rawValue)-\(from.timeIntervalSince1970)" }
    public var deviceKind: DeviceKind
    public var from: Date
    public var to: Date
    public var days: Int

    public init(deviceKind: DeviceKind, from: Date, to: Date, days: Int) {
        self.deviceKind = deviceKind
        self.from = from
        self.to = to
        self.days = days
    }
}

public struct GapReport: Sendable {
    public var referenceDate: Date
    public var deviceStatuses: [DeviceGapStatus]
    public var sequenceGaps: [SequenceGap]
    public var pairedLagDays: Int?
    public var pairedLagDescription: String?
    public var overallSeverity: GapSeverity

    public init(
        referenceDate: Date,
        deviceStatuses: [DeviceGapStatus],
        sequenceGaps: [SequenceGap],
        pairedLagDays: Int?,
        pairedLagDescription: String?,
        overallSeverity: GapSeverity
    ) {
        self.referenceDate = referenceDate
        self.deviceStatuses = deviceStatuses
        self.sequenceGaps = sequenceGaps
        self.pairedLagDays = pairedLagDays
        self.pairedLagDescription = pairedLagDescription
        self.overallSeverity = overallSeverity
    }

    public func status(for deviceKind: DeviceKind) -> DeviceGapStatus? {
        deviceStatuses.first { $0.deviceKind == deviceKind }
    }

    public var alerts: [DeviceGapStatus] {
        deviceStatuses.filter { $0.severity != .ok }
    }
}

/// 双端与序列内部数据中断检测。
public enum DataGapDetector {
    public static func evaluate(
        iphoneDates: [Date],
        watchDates: [Date],
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> GapReport {
        let allDates = iphoneDates + watchDates
        let latestRecord = allDates.max()
        let effectiveReference = max(referenceDate, latestRecord ?? referenceDate)

        let iphoneStatus = status(
            dates: iphoneDates,
            deviceKind: .iphone,
            referenceDate: effectiveReference,
            calendar: calendar
        )
        let watchStatus = status(
            dates: watchDates,
            deviceKind: .watch,
            referenceDate: effectiveReference,
            calendar: calendar
        )

        var lagDays: Int?
        var lagDescription: String?
        if let iphoneLast = iphoneStatus.lastRecordDate, let watchLast = watchStatus.lastRecordDate {
            let lag = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: min(iphoneLast, watchLast)),
                to: calendar.startOfDay(for: max(iphoneLast, watchLast))
            ).day ?? 0
            if lag >= 2 {
                lagDays = lag
                let lagging = watchLast < iphoneLast ? "Apple Watch" : "iPhone"
                lagDescription = "\(lagging) 记录落后另一端 \(lag) 天"
            }
        }

        let sequenceGaps = sequenceGaps(dates: iphoneDates, deviceKind: .iphone, calendar: calendar)
            + sequenceGaps(dates: watchDates, deviceKind: .watch, calendar: calendar)

        let overall = max(iphoneStatus.severity, watchStatus.severity)
        return GapReport(
            referenceDate: effectiveReference,
            deviceStatuses: [iphoneStatus, watchStatus],
            sequenceGaps: sequenceGaps.sorted { $0.days > $1.days },
            pairedLagDays: lagDays,
            pairedLagDescription: lagDescription,
            overallSeverity: overall
        )
    }

    private static func status(
        dates: [Date],
        deviceKind: DeviceKind,
        referenceDate: Date,
        calendar: Calendar
    ) -> DeviceGapStatus {
        guard let last = dates.max() else {
            return DeviceGapStatus(
                deviceKind: deviceKind,
                lastRecordDate: nil,
                daysSinceLast: nil,
                severity: .ok,
                recordCount: 0
            )
        }
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: last),
            to: calendar.startOfDay(for: referenceDate)
        ).day ?? 0
        let severity: GapSeverity
        switch days {
        case 2...6: severity = .warning
        case 7...: severity = .critical
        default: severity = .ok
        }
        return DeviceGapStatus(
            deviceKind: deviceKind,
            lastRecordDate: last,
            daysSinceLast: max(days, 0),
            severity: severity,
            recordCount: dates.count
        )
    }

    private static func sequenceGaps(
        dates: [Date],
        deviceKind: DeviceKind,
        calendar: Calendar,
        minimumGapDays: Int = 2
    ) -> [SequenceGap] {
        guard dates.count >= 2 else { return [] }
        let uniqueDays = Array(Set(dates.map { calendar.startOfDay(for: $0) })).sorted()
        guard uniqueDays.count >= 2 else { return [] }
        var gaps: [SequenceGap] = []
        for index in 1..<uniqueDays.count {
            let previous = uniqueDays[index - 1]
            let current = uniqueDays[index]
            let days = calendar.dateComponents([.day], from: previous, to: current).day ?? 0
            if days >= minimumGapDays {
                gaps.append(SequenceGap(deviceKind: deviceKind, from: previous, to: current, days: days))
            }
        }
        return gaps
    }
}
