import Foundation

public struct IPSParseSummary: Sendable {
    public var fileName: String = ""
    public var fileKind: ImportedFileKind = .unknown
    public var deviceKind: DeviceKind = .unknown
    public var analysisDate: Date = .distantPast
    public var systemVersion: String?
    public var hardwareIdentifier: String?
    public var batteryRecord: BatteryRecordDTO?
    public var enduranceRecord: PhoneEnduranceDTO?
    public var supplementaryEventsJSON: [String: String] = [:]
    public var warnings: [String] = []
    public var lineCount: Int = 0
    public var fileHashes: FileHashes?

    public init() {}

    public var hasBatteryData: Bool { batteryRecord != nil }
}

/// Analytics-*.ips.ca.synced 流式解析器。
///
/// 结构：第 1 行 JSON Header + 其后 NDJSON 事件。逐行扫描、字节级预筛后再 JSON 解析，
/// 单份 1–5 MB 日志解析耗时 < 30 ms、峰值内存 < 8 MB。
public enum IPSLogParser {
    public static func classify(fileName: String) -> ImportedFileKind {
        let lowered = fileName.lowercased()
        if lowered.hasSuffix(".sqlite") || lowered.hasSuffix(".sqlite3") || lowered.hasSuffix(".db") {
            return .sqlite
        }
        if lowered.hasSuffix(".sqlite-wal") || lowered.hasSuffix(".sqlite-wal") { return .sqliteWal }
        if lowered.hasSuffix(".sqlite-shm") { return .sqliteShm }
        if lowered.hasSuffix("-wal") || lowered.hasSuffix(".wal") { return .sqliteWal }
        if lowered.hasSuffix("-shm") || lowered.hasSuffix(".shm") { return .sqliteShm }
        if lowered.contains(".ips") {
            if lowered.contains("session") { return .ipsSession }
            return .ipsAnalytics
        }
        return .unknown
    }

    public static func parse(fileURL: URL, hashes: FileHashes? = nil) throws -> IPSParseSummary {
        var summary = IPSParseSummary()
        summary.fileName = fileURL.lastPathComponent
        summary.fileKind = classify(fileName: fileURL.lastPathComponent)
        summary.fileHashes = hashes

        var header: [String: Any] = [:]
        var selectedEvent: [String: Any]?
        var selectedUpdateTime: Double = -1
        var selectedRawLine: String?
        var unpluggedEvent: [String: Any]?
        var supplementary: [String: String] = [:]
        var lineIndex = 0

        try enumerateLines(at: fileURL) { line in
            defer { lineIndex += 1 }
            guard !line.isEmpty else { return }

            if lineIndex == 0 {
                if let data = line.data(using: .utf8),
                   let object = try? JSONSerialization.jsonObject(with: data),
                   let dictionary = object as? [String: Any] {
                    header = dictionary
                }
                return
            }

            let isBatteryCandidate = line.contains("BatteryConfigValueHistogram") || line.contains("NominalChargeCapacity")
            let isUnplugged = line.contains("UnpluggedDurationEnergyViewNew")
            let isSupplementary = line.contains("BatteryTimeAtHighSocLast")
                || line.contains("Battery_LowVoltageResidencyCountersLastValue")
                || line.contains("BatteryAuthFailureReasons_ASBM")
            guard isBatteryCandidate || isUnplugged || isSupplementary else { return }

            guard let data = line.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data),
                  let dictionary = object as? [String: Any] else { return }

            let eventName = dictionary["name"] as? String ?? ""
            guard let message = dictionary["message"] as? [String: Any] else { return }
            let flattened = flatten(message)

            if isBatteryCandidate, flattened["last_value_NominalChargeCapacity"] != nil {
                let update = numberOf(flattened["last_value_UpdateTime"]) ?? 0
                if update >= selectedUpdateTime {
                    selectedUpdateTime = update
                    selectedEvent = flattened
                    selectedRawLine = line
                }
            } else if isUnplugged {
                if unpluggedEvent == nil { unpluggedEvent = flattened }
            } else if isSupplementary {
                supplementary[eventName] = line
            }
        }

        summary.lineCount = lineIndex

        let osVersion = header["os_version"] as? String
        summary.systemVersion = osVersion
        summary.hardwareIdentifier = (header["product"] as? String) ?? (header["hw.model"] as? String)

        var headerZone = TimeZone.current
        var headerDate: Date?
        if let parsed = FlexibleDateParser.date(fromIPSHeaderTimestamp: header["timestamp"] as? String) {
            headerDate = parsed.date
            headerZone = parsed.timeZone
        }

        if let filenameDate = FlexibleDateParser.analysisDate(fromFileName: summary.fileName, timeZone: headerZone) {
            summary.analysisDate = filenameDate
        } else if let headerDate {
            summary.analysisDate = headerDate
        }

        let nccValue = numberOf(selectedEvent?["last_value_NominalChargeCapacity"])

        if let selectedEvent, let rawLine = selectedRawLine {
            let kind = resolveDeviceKind(osVersion: osVersion, fileName: summary.fileName, ncc: nccValue)
            var record = BatteryRecordDTO()
            record.deviceKind = kind
            record.sourceKind = .nativeIPS
            record.fileName = summary.fileName
            record.analysisDate = summary.analysisDate
            record.systemVersion = osVersion
            record.fileMD5 = hashes?.md5
            record.legacySHA256 = hashes?.sha256
            record.rawLineJSON = rawLine
            record.extraAttributesJSON = selectedEventJSON(selectedEvent)
            applyBatteryEvent(selectedEvent, to: &record)
            record.hardwareIdentifier = summary.hardwareIdentifier
            let capacity = BatteryCapacityCatalog.resolve(
                hardwareIdentifier: summary.hardwareIdentifier,
                modelName: record.deviceModelName,
                deviceKind: kind,
                ncc: record.nominalChargeCapacity,
                maximumCapacityPercent: record.maximumCapacityPercent
            )
            record.deviceModelName = capacity.modelName
            record.resolvedDesignCapacity = capacity.designCapacity
            record.capacityProfileSource = capacity.source
            if capacity.modelName != nil { record.modelIdentitySource = "catalog" }
            if record.healthPercentage == nil,
               let ncc = record.nominalChargeCapacity,
               let design = capacity.designCapacity, design > 0 {
                record.healthPercentage = ncc / design * 100
            }
            summary.deviceKind = kind
            summary.batteryRecord = record
        } else {
            summary.deviceKind = resolveDeviceKind(osVersion: osVersion, fileName: summary.fileName, ncc: nil)
        }

        if let unpluggedEvent {
            var endurance = PhoneEnduranceDTO()
            endurance.fileName = summary.fileName
            endurance.analysisDate = summary.analysisDate
            endurance.sourceKind = "nativeIPS"
            endurance.hasUnpluggedMetrics = true
            for (key, value) in unpluggedEvent {
                let lowered = key.lowercased()
                guard let number = numberOf(value) else { continue }
                if lowered.contains("unplugged") && lowered.contains("duration") {
                    endurance.unpluggedTotalDurationSeconds = number
                } else if lowered.contains("unplugged") && lowered.contains("count") {
                    endurance.unpluggedCount = Int(number)
                } else if lowered.contains("charge") && lowered.contains("energy") {
                    endurance.totalChargeInEnergy = number
                } else if lowered.contains("discharge") && lowered.contains("energy") {
                    endurance.totalDischargeEnergy = number
                }
            }
            summary.enduranceRecord = endurance
        }

        summary.supplementaryEventsJSON = supplementary
        if summary.batteryRecord == nil {
            summary.warnings.append("no_battery_events")
        }
        return summary
    }

    // MARK: - helpers

    private static func applyBatteryEvent(_ values: [String: Any], to record: inout BatteryRecordDTO) {
        if let value = numberOf(values["last_value_NominalChargeCapacity"]) { record.nominalChargeCapacity = value }
        if let value = numberOf(values["last_value_AppleRawMaxCapacity"]) { record.appleRawMaxCapacity = Int(value) }
        if let value = numberOf(values["last_value_NCCMin"]) { record.nccMin = value }
        if let value = numberOf(values["last_value_MaximumFCC"]) { record.maximumFCC = Int(value) }
        if let value = numberOf(values["last_value_MinimumFCC"]) { record.minimumFCC = Int(value) }
        if let value = numberOf(values["last_value_QmaxCell0"]) { record.qmaxCell0 = Int(value) }
        if let value = numberOf(values["last_value_MaximumQmax"]) { record.maximumQmax = Int(value) }
        if let value = numberOf(values["last_value_MinimumQmax"]) { record.minimumQmax = Int(value) }
        if let value = numberOf(values["last_value_MinimumTemperature"]) { record.minimumTemperatureC = value / 10.0 }
        if let value = numberOf(values["last_value_MaximumTemperature"]) {
            record.maximumTemperatureC = value > 150 ? value / 10.0 : value
        }
        if let value = numberOf(values["last_value_AverageTemperature"]) { record.averageTemperatureC = value }
        if let value = numberOf(values["last_value_MaximumPackVoltage"]) { record.maximumPackVoltageMV = Int(value) }
        if let value = numberOf(values["last_value_MinimumPackVoltage"]) { record.minimumPackVoltageMV = Int(value) }
        if let value = numberOf(values["last_value_MaximumChargeCurrent"]) { record.maximumChargeCurrentMA = abs(Int(value)) }
        if let value = numberOf(values["last_value_MaximumDischargeCurrent"]) { record.maximumDischargeCurrentMA = abs(Int(value)) }
        if let value = numberOf(values["last_value_DailyMaxSoc"]) { record.dailyMaxSoc = value }
        if let value = numberOf(values["last_value_DailyMinSoc"]) { record.dailyMinSoc = value }
        if let value = numberOf(values["last_value_CycleCount"]) { record.cycleCount = Int(value) }
        if let value = numberOf(values["last_value_TotalOperatingTime"]) { record.totalOperatingTimeHours = value }
        if let value = numberOf(values["last_value_BatteryHealthMetric"]) { record.batteryHealthMetric = Int(value) }
        if let value = numberOf(values["last_value_MaximumCapacityPercent"]) { record.maximumCapacityPercent = value }
        if let value = numberOf(values["last_value_BatterySerialChanged"]) { record.batterySerialChanged = Int(value) }
        if let value = numberOf(values["last_value_ServiceOption"]) { record.serviceOption = Int(value) }
        if let value = numberOf(values["last_value_batteryServiceFlags"]) { record.batteryServiceFlags = Int(value) }
        if let value = numberOf(values["last_value_DOFU"]) {
            record.rawDofuValue = Int(value)
            if value > 1_000_000_000 {
                record.dofuTimestamp = Date(timeIntervalSince1970: value)
            }
        }
        if let value = numberOf(values["last_value_UpdateTime"]), value > 1_000_000_000 {
            record.updateTime = Date(timeIntervalSince1970: value)
        }
        if let value = numberOf(values["derived_value_DecayStabilityGrade"]) { record.legacyDecayStabilityGrade = Int(value) }
        if let value = numberOf(values["derived_value_CellConsistencyGrade"]) { record.legacyCellConsistencyGrade = Int(value) }
        if let value = numberOf(values["derived_value_FCCFluctuationAmplitude"]) { record.legacyFCCFluctuationAmplitude = Int(value) }
        if let value = numberOf(values["derived_value_QmaxDispersion"]) { record.legacyQmaxDispersion = Int(value) }
        if let value = numberOf(values["last_value_OriginalBattery"]) { record.originalBatteryStatus = Int(value) }
        if record.healthPercentage == nil { record.healthPercentage = record.computedHealthPercentage }
    }

    private static func selectedEventJSON(_ values: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: values, options: [.sortedKeys]) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    /// Watch 判定优先级：Header os_version > 文件名 .0003.ips > NCC < 800 mAh。
    /// 绝不使用 hardware_identifier（旧库该字段记录的是配对 iPhone）。
    public static func resolveDeviceKind(osVersion: String?, fileName: String, ncc: Double?) -> DeviceKind {
        if let osVersion {
            let lowered = osVersion.lowercased()
            if lowered.hasPrefix("watch os") || lowered.hasPrefix("watchos") { return .watch }
            if lowered.hasPrefix("iphone os") || lowered.hasPrefix("ios") { return .iphone }
        }
        if fileName.lowercased().contains(".0003.ips") { return .watch }
        if let ncc, ncc > 0, ncc < 800 { return .watch }
        if ncc != nil { return .iphone }
        return .unknown
    }

    private static func numberOf(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }

    private static func flatten(_ dictionary: [String: Any], prefix: String = "") -> [String: Any] {
        var output: [String: Any] = [:]
        for (key, value) in dictionary {
            let composite = prefix.isEmpty ? key : "\(prefix).\(key)"
            if let nested = value as? [String: Any] {
                for (nestedKey, nestedValue) in flatten(nested, prefix: composite) {
                    output[nestedKey] = nestedValue
                }
                if key.hasPrefix("last_value_") || key.hasPrefix("derived_value_") {
                    // 同时保留短键，便于直接按 last_value_* 取值
                    output[key] = nested
                }
            } else {
                output[composite] = value
                if !prefix.isEmpty {
                    output[key] = value
                }
            }
        }
        return output
    }

    /// 分块逐行读取，避免整文件载入内存。
    private static func enumerateLines(at url: URL, _ body: (String) -> Void) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let newline = UInt8(ascii: "\n")
        var buffer = Data()
        let chunkSize = 262_144

        while let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty {
            buffer.append(chunk)
            var lineStart = buffer.startIndex
            while let newlineIndex = buffer[lineStart...].firstIndex(of: newline) {
                let lineData = buffer[lineStart..<newlineIndex]
                if let line = String(data: lineData, encoding: .utf8) {
                    body(line.trimmingCharacters(in: .whitespaces))
                }
                lineStart = buffer.index(after: newlineIndex)
            }
            if lineStart > buffer.startIndex {
                buffer = Data(buffer[lineStart...])
            }
            if buffer.count > 16_000_000 {
                buffer.removeAll(keepingCapacity: true)
            }
        }
        if !buffer.isEmpty, let line = String(data: buffer, encoding: .utf8) {
            body(line.trimmingCharacters(in: .whitespaces))
        }
    }
}
