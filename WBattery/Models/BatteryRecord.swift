import Foundation
import SwiftData
import WBatteryShared

/// 统一映射旧库 battery_data / watch_battery_data 与原生 .ips 解析结果的核心记录。
@Model
final class BatteryRecord {
    #Index<BatteryRecord>([\.deviceKindRaw, \.analysisDate], [\.fileMD5], [\.legacySHA256], [\.fileName])

    @Attribute(.unique) var compositeKey: String = ""
    var deviceKindRaw: String = DeviceKind.iphone.rawValue
    var fileName: String = ""
    var fileURLPath: String?
    var fileMD5: String?
    var legacySHA256: String?
    var analysisDate: Date = Date(timeIntervalSince1970: 0)
    var sourceKindRaw: String = ImportSourceKind.nativeIPS.rawValue

    var systemVersion: String?
    var hardwareIdentifier: String?
    var deviceModelName: String?
    var deviceID: String?
    var sourceDeviceKey: String?
    var productSKUSuffix: String?
    var productMarket: String?
    var modelIdentitySource: String?

    var nominalChargeCapacity: Double?
    var nccMin: Double?
    var resolvedDesignCapacity: Double?
    var healthPercentage: Double?
    var maximumCapacityPercent: Double?
    var capacityProfileVersion: String?
    var capacityProfileSource: String?

    var cycleCount: Int?
    var totalOperatingTimeHours: Double?
    var dailyMinSoc: Double?
    var dailyMaxSoc: Double?

    var averageTemperatureC: Double?
    var maximumTemperatureC: Double?
    var minimumTemperatureC: Double?

    var isAuthenticAccessory: Int?
    var originalBatteryStatus: Int?
    var batterySerialChanged: Int?
    var batteryServiceFlags: Int?
    var serviceOption: Int?
    var batteryResetPending: Bool = false
    var hasEnduranceAnalysis: Bool = false

    var appleRawMaxCapacity: Int?
    var maximumFCC: Int?
    var minimumFCC: Int?
    var qmaxCell0: Int?
    var maximumQmax: Int?
    var minimumQmax: Int?
    var maximumPackVoltageMV: Int?
    var minimumPackVoltageMV: Int?
    var maximumChargeCurrentMA: Int?
    var maximumDischargeCurrentMA: Int?
    var batteryHealthMetric: Int?
    var dofuTimestamp: Date?
    var rawDofuValue: Int?
    var updateTime: Date?
    var legacyDecayStabilityGrade: Int?
    var legacyCellConsistencyGrade: Int?
    var legacyFCCFluctuationAmplitude: Int?
    var legacyQmaxDispersion: Int?

    var isThermalFCCAnomaly: Bool = false
    var thermalAnomalyReason: String?
    var rolling30dNCCMedian: Double?
    var rolling30dNCCMAD: Double?
    var cellStabilityScore: Double?
    var cellStabilityRank: String?

    var rawLineJSON: String?
    var batteryExtraDataJSON: String?
    var extraAttributesJSON: String?

    @Relationship(deleteRule: .nullify) var importBatch: ImportBatch?

    init(dto: BatteryRecordDTO) {
        self.compositeKey = dto.compositeKey
        self.deviceKindRaw = dto.deviceKind.rawValue
        self.fileName = dto.fileName
        self.analysisDate = dto.analysisDate
        apply(dto)
    }

    func apply(_ dto: BatteryRecordDTO) {
        compositeKey = dto.compositeKey
        deviceKindRaw = dto.deviceKind.rawValue
        fileName = dto.fileName
        fileURLPath = dto.fileURLPath
        fileMD5 = dto.fileMD5
        legacySHA256 = dto.legacySHA256
        analysisDate = dto.analysisDate
        sourceKindRaw = dto.sourceKind.rawValue

        systemVersion = dto.systemVersion
        hardwareIdentifier = dto.hardwareIdentifier
        deviceModelName = dto.deviceModelName
        deviceID = dto.deviceID
        sourceDeviceKey = dto.sourceDeviceKey
        productSKUSuffix = dto.productSKUSuffix
        productMarket = dto.productMarket
        modelIdentitySource = dto.modelIdentitySource

        nominalChargeCapacity = dto.nominalChargeCapacity
        nccMin = dto.nccMin
        resolvedDesignCapacity = dto.resolvedDesignCapacity
        healthPercentage = dto.healthPercentage
        maximumCapacityPercent = dto.maximumCapacityPercent
        capacityProfileVersion = dto.capacityProfileVersion
        capacityProfileSource = dto.capacityProfileSource

        cycleCount = dto.cycleCount
        totalOperatingTimeHours = dto.totalOperatingTimeHours
        dailyMinSoc = dto.dailyMinSoc
        dailyMaxSoc = dto.dailyMaxSoc

        averageTemperatureC = dto.averageTemperatureC
        maximumTemperatureC = dto.maximumTemperatureC
        minimumTemperatureC = dto.minimumTemperatureC

        isAuthenticAccessory = dto.isAuthenticAccessory
        originalBatteryStatus = dto.originalBatteryStatus
        batterySerialChanged = dto.batterySerialChanged
        batteryServiceFlags = dto.batteryServiceFlags
        serviceOption = dto.serviceOption
        batteryResetPending = dto.batteryResetPending
        hasEnduranceAnalysis = dto.hasEnduranceAnalysis

        appleRawMaxCapacity = dto.appleRawMaxCapacity
        maximumFCC = dto.maximumFCC
        minimumFCC = dto.minimumFCC
        qmaxCell0 = dto.qmaxCell0
        maximumQmax = dto.maximumQmax
        minimumQmax = dto.minimumQmax
        maximumPackVoltageMV = dto.maximumPackVoltageMV
        minimumPackVoltageMV = dto.minimumPackVoltageMV
        maximumChargeCurrentMA = dto.maximumChargeCurrentMA
        maximumDischargeCurrentMA = dto.maximumDischargeCurrentMA
        batteryHealthMetric = dto.batteryHealthMetric
        dofuTimestamp = dto.dofuTimestamp
        rawDofuValue = dto.rawDofuValue
        updateTime = dto.updateTime
        legacyDecayStabilityGrade = dto.legacyDecayStabilityGrade
        legacyCellConsistencyGrade = dto.legacyCellConsistencyGrade
        legacyFCCFluctuationAmplitude = dto.legacyFCCFluctuationAmplitude
        legacyQmaxDispersion = dto.legacyQmaxDispersion

        isThermalFCCAnomaly = dto.isThermalFCCAnomaly
        thermalAnomalyReason = dto.thermalAnomalyReason
        rolling30dNCCMedian = dto.rolling30dNCCMedian
        rolling30dNCCMAD = dto.rolling30dNCCMAD
        cellStabilityScore = dto.cellStabilityScore
        cellStabilityRank = dto.cellStabilityRank

        rawLineJSON = dto.rawLineJSON
        batteryExtraDataJSON = dto.batteryExtraDataJSON
        extraAttributesJSON = dto.extraAttributesJSON
    }

    var deviceKind: DeviceKind {
        get { DeviceKind(rawValue: deviceKindRaw) ?? .unknown }
        set { deviceKindRaw = newValue.rawValue }
    }

    var sourceKind: ImportSourceKind {
        get { ImportSourceKind(rawValue: sourceKindRaw) ?? .nativeIPS }
        set { sourceKindRaw = newValue.rawValue }
    }

    /// 设计容量：优先落库值，其次按硬件标识/机型名从目录补全，
    /// 最后由日志里的 MaximumCapacityPercent 反推，保证健康度总能显示。
    var effectiveDesignCapacity: Double? {
        if let design = resolvedDesignCapacity, design > 0 { return design }
        return BatteryCapacityCatalog.resolve(
            hardwareIdentifier: hardwareIdentifier,
            modelName: deviceModelName,
            deviceKind: deviceKind,
            ncc: nominalChargeCapacity,
            maximumCapacityPercent: maximumCapacityPercent
        ).designCapacity
    }

    var computedHealthPercentage: Double? {
        guard let ncc = nominalChargeCapacity, let design = effectiveDesignCapacity, design > 0 else {
            return nil
        }
        return ncc / design * 100.0
    }

    var resolvedHealthPercentage: Double? {
        healthPercentage ?? computedHealthPercentage ?? maximumCapacityPercent
    }

    var healthFraction: Double? {
        resolvedHealthPercentage.map { $0 / 100.0 }
    }

    var qmaxDispersionRatio: Double? {
        guard let dispersion = legacyQmaxDispersion, let cell0 = qmaxCell0, cell0 > 0 else { return nil }
        return Double(dispersion) / Double(cell0)
    }

    var hasThermalLockIn: Bool {
        legacyFCCFluctuationAmplitude != nil && (legacyDecayStabilityGrade ?? 3) == 0
    }

    var serviceFlagsDescription: String {
        guard let flags = batteryServiceFlags else { return "—" }
        return "\(flags) (0b\(String(flags, radix: 2)))"
    }

    var stabilityPoint: StabilityPoint {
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

    func toDTO() -> BatteryRecordDTO {
        var dto = BatteryRecordDTO()
        dto.deviceKind = deviceKind
        dto.fileName = fileName
        dto.fileMD5 = fileMD5
        dto.legacySHA256 = legacySHA256
        dto.analysisDate = analysisDate
        dto.sourceKind = sourceKind
        dto.systemVersion = systemVersion
        dto.hardwareIdentifier = hardwareIdentifier
        dto.deviceModelName = deviceModelName
        dto.nominalChargeCapacity = nominalChargeCapacity
        dto.nccMin = nccMin
        dto.resolvedDesignCapacity = resolvedDesignCapacity
        dto.healthPercentage = healthPercentage
        dto.maximumCapacityPercent = maximumCapacityPercent
        dto.cycleCount = cycleCount
        dto.totalOperatingTimeHours = totalOperatingTimeHours
        dto.dailyMinSoc = dailyMinSoc
        dto.dailyMaxSoc = dailyMaxSoc
        dto.averageTemperatureC = averageTemperatureC
        dto.maximumTemperatureC = maximumTemperatureC
        dto.minimumTemperatureC = minimumTemperatureC
        dto.batteryServiceFlags = batteryServiceFlags
        dto.appleRawMaxCapacity = appleRawMaxCapacity
        dto.maximumFCC = maximumFCC
        dto.minimumFCC = minimumFCC
        dto.qmaxCell0 = qmaxCell0
        dto.maximumQmax = maximumQmax
        dto.minimumQmax = minimumQmax
        dto.legacyFCCFluctuationAmplitude = legacyFCCFluctuationAmplitude
        dto.legacyQmaxDispersion = legacyQmaxDispersion
        dto.legacyDecayStabilityGrade = legacyDecayStabilityGrade
        dto.legacyCellConsistencyGrade = legacyCellConsistencyGrade
        dto.rawLineJSON = rawLineJSON
        dto.batteryExtraDataJSON = batteryExtraDataJSON
        dto.extraAttributesJSON = extraAttributesJSON
        return dto
    }
}
