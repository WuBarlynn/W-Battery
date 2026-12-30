import Foundation

/// 单条电池记录的平台无关传输对象：SQLite 迁移与 .ips 解析共用同一结构，
/// 由 App 层映射为 SwiftData 模型。
public struct BatteryRecordDTO: Sendable, Hashable {
    public var deviceKind: DeviceKind = .unknown
    public var fileName: String = ""
    public var fileURLPath: String?
    public var fileMD5: String?
    public var legacySHA256: String?
    public var analysisDate: Date = .distantPast
    public var sourceKind: ImportSourceKind = .nativeIPS

    public var systemVersion: String?
    public var hardwareIdentifier: String?
    public var deviceModelName: String?
    public var deviceID: String?
    public var sourceDeviceKey: String?
    public var productSKUSuffix: String?
    public var productMarket: String?
    public var modelIdentitySource: String?

    public var nominalChargeCapacity: Double?
    public var nccMin: Double?
    public var resolvedDesignCapacity: Double?
    public var healthPercentage: Double?
    public var maximumCapacityPercent: Double?
    public var capacityProfileVersion: String?
    public var capacityProfileSource: String?

    public var cycleCount: Int?
    public var totalOperatingTimeHours: Double?
    public var dailyMinSoc: Double?
    public var dailyMaxSoc: Double?

    public var averageTemperatureC: Double?
    public var maximumTemperatureC: Double?
    public var minimumTemperatureC: Double?

    public var isAuthenticAccessory: Int?
    public var originalBatteryStatus: Int?
    public var batterySerialChanged: Int?
    public var batteryServiceFlags: Int?
    public var serviceOption: Int?
    public var batteryResetPending: Bool = false
    public var hasEnduranceAnalysis: Bool = false

    public var appleRawMaxCapacity: Int?
    public var maximumFCC: Int?
    public var minimumFCC: Int?
    public var qmaxCell0: Int?
    public var maximumQmax: Int?
    public var minimumQmax: Int?
    public var maximumPackVoltageMV: Int?
    public var minimumPackVoltageMV: Int?
    public var maximumChargeCurrentMA: Int?
    public var maximumDischargeCurrentMA: Int?
    public var batteryHealthMetric: Int?
    public var dofuTimestamp: Date?
    public var rawDofuValue: Int?
    public var updateTime: Date?
    public var legacyDecayStabilityGrade: Int?
    public var legacyCellConsistencyGrade: Int?
    public var legacyFCCFluctuationAmplitude: Int?
    public var legacyQmaxDispersion: Int?

    public var isThermalFCCAnomaly: Bool = false
    public var thermalAnomalyReason: String?
    public var rolling30dNCCMedian: Double?
    public var rolling30dNCCMAD: Double?
    public var cellStabilityScore: Double?
    public var cellStabilityRank: String?

    public var rawLineJSON: String?
    public var batteryExtraDataJSON: String?
    public var extraAttributesJSON: String?

    public init() {}

    public var compositeKey: String {
        "\(deviceKind.rawValue)|\(fileName)"
    }

    /// NCC / 设计容量 推导的真实健康度（%）。
    public var computedHealthPercentage: Double? {
        guard let ncc = nominalChargeCapacity, let design = resolvedDesignCapacity, design > 0 else {
            return nil
        }
        return ncc / design * 100.0
    }

    /// 优先使用库中 health_percentage，缺失时按公式推导。
    public var resolvedHealthPercentage: Double? {
        healthPercentage ?? computedHealthPercentage
    }

    public var healthFraction: Double? {
        guard let value = resolvedHealthPercentage else { return nil }
        return value / 100.0
    }

    /// 电芯一致性归一化离散率（QmaxDispersion / QmaxCell0）。
    public var qmaxDispersionRatio: Double? {
        guard let dispersion = legacyQmaxDispersion, let cell0 = qmaxCell0, cell0 > 0 else { return nil }
        return Double(dispersion) / Double(cell0)
    }

    public var stabilityPoint: StabilityPoint {
        StabilityPoint(
            date: analysisDate,
            minimumFCC: minimumFCC,
            maximumFCC: maximumFCC,
            nominalChargeCapacity: nominalChargeCapacity,
            appleRawMaxCapacity: appleRawMaxCapacity.map(Double.init),
            qmaxCell0: qmaxCell0.map(Double.init),
            minimumTemperatureC: minimumTemperatureC,
            healthPercentage: resolvedHealthPercentage,
            cycleCount: cycleCount
        )
    }
}
