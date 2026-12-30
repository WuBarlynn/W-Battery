import Foundation

/// endurance_analysis（56 列）→ PhoneEnduranceRecord 的传输对象。
public struct PhoneEnduranceDTO: Sendable, Hashable {
    public var fileName: String = ""
    public var analysisDate: Date = .distantPast
    public var createdAt: Date?
    public var updatedAt: Date?
    public var sourceKind: String = "legacy"

    public var score: Int?
    public var grade: String?
    public var briefDescription: String?
    public var reasonSummary: String?
    public var reasonItemsJSON: String?
    public var isScoreAvailable: Bool = false

    public var screenOnUnpluggedHours: Double?
    public var screenOnChargingHours: Double?
    public var totalScreenOnHours: Double?
    public var screenOnDisplayText: String?

    public var totalDurationHours: Double?
    public var standbyUnpluggedHours: Double?
    public var backgroundUnpluggedHours: Double?
    public var deepStandbyUnpluggedHours: Double?
    public var screenOffChargingHours: Double?
    public var pluggedIdleHours: Double?
    public var chargingHoursTotal: Double?

    public var screenOnUnpluggedPowerIndex: Double?
    public var standbyPowerIndex: Double?
    public var backgroundPowerIndex: Double?
    public var deepStandbyPowerIndex: Double?
    public var screenOffChargingPowerIndex: Double?
    public var screenOnChargingPowerIndex: Double?
    public var pluggedIdlePowerIndex: Double?

    public var wifiPrimarySeconds: Double?
    public var cellularPrimarySeconds: Double?
    public var unknownPrimarySeconds: Double?
    public var hasPrimaryNetworkMetrics: Bool = false

    public var bluetoothConnectedHours: Double?
    public var hasBluetoothMetrics: Bool = false
    public var lowPowerOnHours: Double?
    public var lowPowerToggleCount: Int?

    public var optimizedChargingEnabled: Bool = false
    public var optimizedChargingEngagedCount: Int?
    public var optimizedChargingIdleHours: Double?
    public var smartChargingEnabled: Bool = false
    public var smartChargingEngagedCount: Int?
    public var smartChargingChargeLimited: Bool = false

    public var wirelessScreenOnSeconds: Double?
    public var wirelessScreenOffSeconds: Double?
    public var wirelessTotalSeconds: Double?
    public var hasWirelessUsageMetrics: Bool = false

    public var unpluggedTotalDurationSeconds: Double?
    public var unpluggedCount: Int?
    public var hasUnpluggedMetrics: Bool = false

    public var topCategory1: String?
    public var topCategory2: String?
    public var topCategory3: String?
    public var highEngagementCategory1: String?
    public var highEngagementCategory2: String?

    public var totalChargeInEnergy: Double?
    public var totalDischargeEnergy: Double?
    public var backgroundWakeEventCount: Int?
    public var screenOnStateChangeCount: Int?
    public var slowChargingReasonCode: Int?
    public var hasSlowCharging: Bool = false

    public var extraAttributesJSON: String?

    public init() {}

    public var topCategories: [String] {
        [topCategory1, topCategory2, topCategory3].compactMap { $0 }.filter { !$0.isEmpty }
    }

    public var highEngagementCategories: [String] {
        [highEngagementCategory1, highEngagementCategory2].compactMap { $0 }.filter { !$0.isEmpty }
    }
}

public struct ScreenOnEnduranceDTO: Sendable, Hashable {
    public var fileName: String = ""
    public var analysisDate: Date = .distantPast
    public var screenOnUnpluggedHours: Double = 0
    public var screenOnChargingHours: Double?
    public var screenOnUnpluggedPowerIndex: Double?
    public var totalDurationHours: Double?
    public var summaryNotes: String?
    public var payloadJSON: String = "{}"
    public var sourceKind: String = "legacy"
    public var updatedAt: Date = .distantPast

    public init() {}
}

public struct WatchEnduranceDTO: Sendable, Hashable {
    public var fileName: String = ""
    public var analysisDate: Date = .distantPast
    public var osVersion: String?
    public var unpluggedDurationSeconds: Double?
    public var screenOnSeconds: Double?
    public var screenOnCount: Int?
    public var wristActiveSeconds: Double?
    public var backgroundWakeSeconds: Double?
    public var deepStandbySeconds: Double?
    public var magneticChargingSeconds: Double?
    public var bluetoothConnectedSeconds: Double?
    public var batteryHealthPercent: Double?
    public var cycleCount: Int?
    public var avgRectifierCurrentMA: Double?
    public var avgRectifierVoltageV: Double?
    public var estimatedRectifierPowerW: Double?
    public var magneticChargingSampleCount: Int?
    public var lowPowerSeconds: Int?
    public var lowPowerToggleCount: Int?
    public var payloadJSON: String?
    public var createdAt: Date?
    public var updatedAt: Date?

    public init() {}
}
