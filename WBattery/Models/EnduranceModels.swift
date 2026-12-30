import Foundation
import SwiftData
import WBatteryShared

@Model
final class PhoneEnduranceRecord {
    #Index<PhoneEnduranceRecord>([\.analysisDate], [\.fileName])

    @Attribute(.unique) var fileName: String = ""
    var analysisDate: Date = Date(timeIntervalSince1970: 0)
    var createdAt: Date?
    var updatedAt: Date?
    var sourceKind: String = "legacy"

    var score: Int?
    var grade: String?
    var briefDescription: String?
    var reasonSummary: String?
    var reasonItemsJSON: String?
    var isScoreAvailable: Bool = false

    var screenOnUnpluggedHours: Double?
    var screenOnChargingHours: Double?
    var totalScreenOnHours: Double?
    var screenOnDisplayText: String?

    var totalDurationHours: Double?
    var standbyUnpluggedHours: Double?
    var backgroundUnpluggedHours: Double?
    var deepStandbyUnpluggedHours: Double?
    var screenOffChargingHours: Double?
    var pluggedIdleHours: Double?
    var chargingHoursTotal: Double?

    var screenOnUnpluggedPowerIndex: Double?
    var standbyPowerIndex: Double?
    var backgroundPowerIndex: Double?
    var deepStandbyPowerIndex: Double?
    var screenOffChargingPowerIndex: Double?
    var screenOnChargingPowerIndex: Double?
    var pluggedIdlePowerIndex: Double?

    var wifiPrimarySeconds: Double?
    var cellularPrimarySeconds: Double?
    var unknownPrimarySeconds: Double?
    var hasPrimaryNetworkMetrics: Bool = false

    var bluetoothConnectedHours: Double?
    var hasBluetoothMetrics: Bool = false
    var lowPowerOnHours: Double?
    var lowPowerToggleCount: Int?

    var optimizedChargingEnabled: Bool = false
    var optimizedChargingEngagedCount: Int?
    var optimizedChargingIdleHours: Double?
    var smartChargingEnabled: Bool = false
    var smartChargingEngagedCount: Int?
    var smartChargingChargeLimited: Bool = false

    var wirelessScreenOnSeconds: Double?
    var wirelessScreenOffSeconds: Double?
    var wirelessTotalSeconds: Double?
    var hasWirelessUsageMetrics: Bool = false

    var unpluggedTotalDurationSeconds: Double?
    var unpluggedCount: Int?
    var hasUnpluggedMetrics: Bool = false

    var topCategory1: String?
    var topCategory2: String?
    var topCategory3: String?
    var highEngagementCategory1: String?
    var highEngagementCategory2: String?

    var totalChargeInEnergy: Double?
    var totalDischargeEnergy: Double?
    var backgroundWakeEventCount: Int?
    var screenOnStateChangeCount: Int?
    var slowChargingReasonCode: Int?
    var hasSlowCharging: Bool = false

    var extraAttributesJSON: String?

    init(dto: PhoneEnduranceDTO) {
        fileName = dto.fileName
        analysisDate = dto.analysisDate
        apply(dto)
    }

    func apply(_ dto: PhoneEnduranceDTO) {
        fileName = dto.fileName
        analysisDate = dto.analysisDate
        createdAt = dto.createdAt
        updatedAt = dto.updatedAt
        sourceKind = dto.sourceKind
        score = dto.score
        grade = dto.grade
        briefDescription = dto.briefDescription
        reasonSummary = dto.reasonSummary
        reasonItemsJSON = dto.reasonItemsJSON
        isScoreAvailable = dto.isScoreAvailable
        screenOnUnpluggedHours = dto.screenOnUnpluggedHours
        screenOnChargingHours = dto.screenOnChargingHours
        totalScreenOnHours = dto.totalScreenOnHours
        screenOnDisplayText = dto.screenOnDisplayText
        totalDurationHours = dto.totalDurationHours
        standbyUnpluggedHours = dto.standbyUnpluggedHours
        backgroundUnpluggedHours = dto.backgroundUnpluggedHours
        deepStandbyUnpluggedHours = dto.deepStandbyUnpluggedHours
        screenOffChargingHours = dto.screenOffChargingHours
        pluggedIdleHours = dto.pluggedIdleHours
        chargingHoursTotal = dto.chargingHoursTotal
        screenOnUnpluggedPowerIndex = dto.screenOnUnpluggedPowerIndex
        standbyPowerIndex = dto.standbyPowerIndex
        backgroundPowerIndex = dto.backgroundPowerIndex
        deepStandbyPowerIndex = dto.deepStandbyPowerIndex
        screenOffChargingPowerIndex = dto.screenOffChargingPowerIndex
        screenOnChargingPowerIndex = dto.screenOnChargingPowerIndex
        pluggedIdlePowerIndex = dto.pluggedIdlePowerIndex
        wifiPrimarySeconds = dto.wifiPrimarySeconds
        cellularPrimarySeconds = dto.cellularPrimarySeconds
        unknownPrimarySeconds = dto.unknownPrimarySeconds
        hasPrimaryNetworkMetrics = dto.hasPrimaryNetworkMetrics
        bluetoothConnectedHours = dto.bluetoothConnectedHours
        hasBluetoothMetrics = dto.hasBluetoothMetrics
        lowPowerOnHours = dto.lowPowerOnHours
        lowPowerToggleCount = dto.lowPowerToggleCount
        optimizedChargingEnabled = dto.optimizedChargingEnabled
        optimizedChargingEngagedCount = dto.optimizedChargingEngagedCount
        optimizedChargingIdleHours = dto.optimizedChargingIdleHours
        smartChargingEnabled = dto.smartChargingEnabled
        smartChargingEngagedCount = dto.smartChargingEngagedCount
        smartChargingChargeLimited = dto.smartChargingChargeLimited
        wirelessScreenOnSeconds = dto.wirelessScreenOnSeconds
        wirelessScreenOffSeconds = dto.wirelessScreenOffSeconds
        wirelessTotalSeconds = dto.wirelessTotalSeconds
        hasWirelessUsageMetrics = dto.hasWirelessUsageMetrics
        unpluggedTotalDurationSeconds = dto.unpluggedTotalDurationSeconds
        unpluggedCount = dto.unpluggedCount
        hasUnpluggedMetrics = dto.hasUnpluggedMetrics
        topCategory1 = dto.topCategory1
        topCategory2 = dto.topCategory2
        topCategory3 = dto.topCategory3
        highEngagementCategory1 = dto.highEngagementCategory1
        highEngagementCategory2 = dto.highEngagementCategory2
        totalChargeInEnergy = dto.totalChargeInEnergy
        totalDischargeEnergy = dto.totalDischargeEnergy
        backgroundWakeEventCount = dto.backgroundWakeEventCount
        screenOnStateChangeCount = dto.screenOnStateChangeCount
        slowChargingReasonCode = dto.slowChargingReasonCode
        hasSlowCharging = dto.hasSlowCharging
        extraAttributesJSON = dto.extraAttributesJSON
    }

    var reasonItems: [ReasonItem] {
        guard let json = reasonItemsJSON, let data = json.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return raw.compactMap { dict in
            guard let title = dict["title"] as? String else { return nil }
            return ReasonItem(
                title: title,
                detail: dict["detail"] as? String ?? "",
                delta: (dict["delta"] as? Double) ?? Double(dict["delta"] as? Int ?? 0)
            )
        }
    }

    var topCategories: [String] {
        [topCategory1, topCategory2, topCategory3].compactMap { $0 }.filter { !$0.isEmpty }
    }

    var highEngagementCategories: [String] {
        [highEngagementCategory1, highEngagementCategory2].compactMap { $0 }.filter { !$0.isEmpty }
    }
}

struct ReasonItem: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var detail: String
    var delta: Double
}

@Model
final class ScreenOnEnduranceRecord {
    @Attribute(.unique) var fileName: String = ""
    var analysisDate: Date = Date(timeIntervalSince1970: 0)
    var screenOnUnpluggedHours: Double = 0
    var screenOnChargingHours: Double?
    var screenOnUnpluggedPowerIndex: Double?
    var totalDurationHours: Double?
    var summaryNotes: String?
    var payloadJSON: String = "{}"
    var sourceKind: String = "legacy"
    var updatedAt: Date = Date(timeIntervalSince1970: 0)

    init(dto: ScreenOnEnduranceDTO) {
        apply(dto)
    }

    func apply(_ dto: ScreenOnEnduranceDTO) {
        fileName = dto.fileName
        analysisDate = dto.analysisDate
        screenOnUnpluggedHours = dto.screenOnUnpluggedHours
        screenOnChargingHours = dto.screenOnChargingHours
        screenOnUnpluggedPowerIndex = dto.screenOnUnpluggedPowerIndex
        totalDurationHours = dto.totalDurationHours
        summaryNotes = dto.summaryNotes
        payloadJSON = dto.payloadJSON
        sourceKind = dto.sourceKind
        updatedAt = dto.updatedAt
    }
}

@Model
final class WatchEnduranceRecord {
    #Index<WatchEnduranceRecord>([\.analysisDate])

    @Attribute(.unique) var fileName: String = ""
    var analysisDate: Date = Date(timeIntervalSince1970: 0)
    var osVersion: String?
    var unpluggedDurationSeconds: Double?
    var screenOnSeconds: Double?
    var screenOnCount: Int?
    var wristActiveSeconds: Double?
    var backgroundWakeSeconds: Double?
    var deepStandbySeconds: Double?
    var magneticChargingSeconds: Double?
    var bluetoothConnectedSeconds: Double?
    var batteryHealthPercent: Double?
    var cycleCount: Int?
    var avgRectifierCurrentMA: Double?
    var avgRectifierVoltageV: Double?
    var estimatedRectifierPowerW: Double?
    var magneticChargingSampleCount: Int?
    var lowPowerSeconds: Int?
    var lowPowerToggleCount: Int?
    var payloadJSON: String?
    var createdAt: Date?
    var updatedAt: Date?

    init(dto: WatchEnduranceDTO) {
        apply(dto)
    }

    func apply(_ dto: WatchEnduranceDTO) {
        fileName = dto.fileName
        analysisDate = dto.analysisDate
        osVersion = dto.osVersion
        unpluggedDurationSeconds = dto.unpluggedDurationSeconds
        screenOnSeconds = dto.screenOnSeconds
        screenOnCount = dto.screenOnCount
        wristActiveSeconds = dto.wristActiveSeconds
        backgroundWakeSeconds = dto.backgroundWakeSeconds
        deepStandbySeconds = dto.deepStandbySeconds
        magneticChargingSeconds = dto.magneticChargingSeconds
        bluetoothConnectedSeconds = dto.bluetoothConnectedSeconds
        batteryHealthPercent = dto.batteryHealthPercent
        cycleCount = dto.cycleCount
        avgRectifierCurrentMA = dto.avgRectifierCurrentMA
        avgRectifierVoltageV = dto.avgRectifierVoltageV
        estimatedRectifierPowerW = dto.estimatedRectifierPowerW
        magneticChargingSampleCount = dto.magneticChargingSampleCount
        lowPowerSeconds = dto.lowPowerSeconds
        lowPowerToggleCount = dto.lowPowerToggleCount
        payloadJSON = dto.payloadJSON
        createdAt = dto.createdAt
        updatedAt = dto.updatedAt
    }

    var decodedPayload: WatchPayload? {
        guard let payloadJSON, let data = payloadJSON.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(WatchPayload.self, from: data)
    }
}

// MARK: - Watch payload 结构

struct WatchPayload: Codable, Sendable {
    struct Segment: Codable, Sendable, Identifiable {
        var id: String
        var index: Int
        var timeLabel: String?
        var screenOnSeconds: Double?
        var wakeSeconds: Double?
        var audioSeconds: Double?
        var totalActiveSeconds: Double?

        var timeText: String {
            timeLabel ?? String(format: "%02d:%02d", index / 4, (index % 4) * 15)
        }
    }

    struct ChargingSegment: Codable, Sendable, Identifiable {
        var id: String
        var index: Int
        var startTimeLabel: String?
        var endTimeLabel: String?
        var batteryLevel: Double?
        var isCharging: Int?
        var isConnected: Int?

        var timeText: String {
            startTimeLabel ?? String(format: "%02d:%02d", index / 4, (index % 4) * 15)
        }

        var isChargingNow: Bool { (isCharging ?? 0) != 0 }
    }

    struct ChargingSession: Codable, Sendable, Identifiable {
        var id: String
        var startTimeLabel: String?
        var endTimeLabel: String?
        var startBatteryLevel: Double?
        var endBatteryLevel: Double?
        var segmentCount: Int?
    }

    struct ActiveDurations: Codable, Sendable {
        var recordedSegmentCount: Int?
        var totalActiveSeconds: Double?
        var totalScreenOnSeconds: Double?
        var totalWakeSeconds: Double?
        var segments: [Segment]?
        var topSegments: [Segment]?
    }

    struct Charging: Codable, Sendable {
        var totalChargingSeconds: Double?
        var segments: [ChargingSegment]?
        var sessions: [ChargingSession]?
    }

    var activeDurations: ActiveDurations?
    var charging: Charging?
}
