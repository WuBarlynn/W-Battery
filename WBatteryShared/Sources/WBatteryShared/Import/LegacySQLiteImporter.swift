import Foundation
import SQLite3

/// 旧版 BatteryData.sqlite（user_version = 19，13 张业务表）迁移引擎。
///
/// 安全约束：
/// - 绝不直接打开用户原始文件：先整组拷贝到临时目录（含 -wal / -shm）。
/// - 存在 -wal 时先以 READWRITE 打开执行 wal_checkpoint(TRUNCATE)，再以 READONLY 读取。
/// - 迁移结束（含异常）立即删除临时目录。
/// - 未知列自动序列化写入 extraAttributesJSON。
public enum LegacySQLiteImporter {
    public static let expectedSchemaVersion = 19

    public static func importDatabase(
        sqliteURL: URL,
        walURL: URL? = nil,
        shmURL: URL? = nil
    ) throws -> LegacyImportResult {
        let fileManager = FileManager.default
        let stageDirectory = fileManager.temporaryDirectory
            .appendingPathComponent("wbattery-sqlite-stage-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: stageDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: stageDirectory) }

        let stagedSQLite = stageDirectory.appendingPathComponent("BatteryData.sqlite")
        let stagedWAL = stageDirectory.appendingPathComponent("BatteryData.sqlite-wal")
        let stagedSHM = stageDirectory.appendingPathComponent("BatteryData.sqlite-shm")

        try copyReplacing(sqliteURL, to: stagedSQLite)
        var walMissing = true
        if let walURL, fileManager.fileExists(atPath: walURL.path) {
            try copyReplacing(walURL, to: stagedWAL)
            walMissing = false
        }
        if let shmURL, fileManager.fileExists(atPath: shmURL.path) {
            try copyReplacing(shmURL, to: stagedSHM)
        }

        if !walMissing {
            let writable = try SQLiteDatabase(path: stagedSQLite.path, flags: SQLITE_OPEN_READWRITE)
            try? writable.execute("PRAGMA wal_checkpoint(TRUNCATE);")
        }

        let database = try SQLiteDatabase(path: stagedSQLite.path, flags: SQLITE_OPEN_READONLY)
        guard let integrity = try database.singleString("PRAGMA integrity_check"),
              integrity.lowercased() == "ok" else {
            throw LegacyImportError.integrityCheckFailed
        }

        var result = LegacyImportResult()
        result.integrityCheckPassed = true
        result.walMissingFallback = walMissing
        result.databaseUserVersion = try database.singleInt("PRAGMA user_version")
        result.fileHashes = try? StreamingHasher.hashFile(at: stagedSQLite)

        if let version = result.databaseUserVersion, version != expectedSchemaVersion {
            result.warnings.append("schema_version_mismatch(\(version))")
        }
        if walMissing {
            result.warnings.append("wal_missing_fallback")
        }

        let tables = Set(try database.tableNames())

        if tables.contains("battery_data") {
            let rows = try database.rows(table: "battery_data")
            result.rowCounts["battery_data"] = rows.count
            result.batteryRecords.append(contentsOf: rows.map {
                mapBatteryRow(Row(values: $0), deviceKind: .iphone)
            })
        }

        if tables.contains("watch_battery_data") {
            let rows = try database.rows(table: "watch_battery_data")
            result.rowCounts["watch_battery_data"] = rows.count
            result.batteryRecords.append(contentsOf: rows.map {
                mapBatteryRow(Row(values: $0), deviceKind: .watch)
            })
        }

        if tables.contains("endurance_analysis") {
            let rows = try database.rows(table: "endurance_analysis")
            result.rowCounts["endurance_analysis"] = rows.count
            result.phoneEnduranceRecords = rows.map { mapPhoneEnduranceRow(Row(values: $0)) }
        }

        if tables.contains("bt_xuhang") {
            let rows = try database.rows(table: "bt_xuhang")
            result.rowCounts["bt_xuhang"] = rows.count
            result.screenOnRecords = rows.map { mapScreenOnRow(Row(values: $0)) }
        }

        if tables.contains("watch_endurance_analysis") {
            let rows = try database.rows(table: "watch_endurance_analysis")
            result.rowCounts["watch_endurance_analysis"] = rows.count
            result.watchEnduranceRecords = rows.map { mapWatchEnduranceRow(Row(values: $0)) }
        }

        if tables.contains("hang_data_file") {
            let rows = try database.rows(table: "hang_data_file")
            result.rowCounts["hang_data_file"] = rows.count
            result.hangTraceFiles = rows.map { mapHangFileRow(Row(values: $0)) }
        }

        if tables.contains("hang_data") {
            let rows = try database.rows(table: "hang_data")
            result.rowCounts["hang_data"] = rows.count
            result.hangTraceEvents = rows.compactMap { mapHangEventRow(Row(values: $0)) }
        }

        if tables.contains("health_history") {
            let rows = try database.rows(table: "health_history")
            result.rowCounts["health_history"] = rows.count
            result.healthSnapshots = rows.map { mapHealthSnapshotRow(Row(values: $0)) }
        }

        if tables.contains("charge_power_session") {
            let sessionRows = try database.rows(table: "charge_power_session")
            result.rowCounts["charge_power_session"] = sessionRows.count
            var samplesBySession: [String: [ChargePowerSampleDTO]] = [:]
            if tables.contains("charge_power_sample") {
                let sampleRows = try database.rows(table: "charge_power_sample")
                result.rowCounts["charge_power_sample"] = sampleRows.count
                for sampleRow in sampleRows {
                    let sample = mapChargeSampleRow(Row(values: sampleRow))
                    samplesBySession[sample.sessionID, default: []].append(sample)
                }
            }
            result.chargePowerSessions = sessionRows.map { raw in
                var session = mapChargeSessionRow(Row(values: raw))
                session.samples = (samplesBySession[session.sessionID] ?? []).sorted { $0.timestamp < $1.timestamp }
                return session
            }
        }

        if tables.contains("charge_power_history") {
            let rows = try database.rows(table: "charge_power_history")
            result.rowCounts["charge_power_history"] = rows.count
            result.chargePowerHistory = rows.map { mapChargeHistoryRow(Row(values: $0)) }
        }

        if tables.contains("battery_manual_reset_state") {
            let rows = try database.rows(table: "battery_manual_reset_state")
            result.rowCounts["battery_manual_reset_state"] = rows.count
            if let first = rows.first {
                result.manualResetBaseline = mapManualResetRow(Row(values: first))
            }
        }

        if tables.contains("file_colors") {
            let rows = try database.rows(table: "file_colors")
            result.rowCounts["file_colors"] = rows.count
            result.fileColorTags = rows.map { mapFileColorRow(Row(values: $0)) }
        }

        return result
    }

    private static func copyReplacing(_ source: URL, to destination: URL) throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: source, to: destination)
    }

    // MARK: - battery_data / watch_battery_data

    private static func mapBatteryRow(_ row: Row, deviceKind: DeviceKind) -> BatteryRecordDTO {
        var dto = BatteryRecordDTO()
        dto.deviceKind = deviceKind
        dto.sourceKind = .legacySQLite
        dto.fileName = row.string("file_name") ?? ""
        dto.fileURLPath = row.string("file_url")
        dto.systemVersion = row.string("system_version")
        dto.hardwareIdentifier = row.string("hardware_identifier")
        dto.deviceModelName = row.string("device_model_name")
        dto.deviceID = row.string("device_id")
        dto.sourceDeviceKey = row.string("source_device_key")
        dto.productSKUSuffix = row.string("product_sku_suffix")
        dto.productMarket = row.string("product_market")
        dto.modelIdentitySource = row.string("model_identity_source")
        dto.capacityProfileVersion = row.string("capacity_profile_version")
        dto.capacityProfileSource = row.string("capacity_profile_source")
        dto.analysisDate = row.dateText("analysis_date") ?? .distantPast
        dto.nominalChargeCapacity = row.double("nominal_charge_capacity")
        dto.nccMin = row.double("ncc_min")
        dto.resolvedDesignCapacity = row.double("resolved_design_capacity")
        dto.healthPercentage = row.double("health_percentage")
        dto.maximumCapacityPercent = row.double("maximum_capacity_percent")
        dto.cycleCount = row.int("cycle_count")
        dto.totalOperatingTimeHours = row.double("total_operating_time")
        dto.dailyMinSoc = row.double("daily_min_soc")
        dto.averageTemperatureC = row.double("average_temperature")
        if let maximum = row.double("maximum_temperature") {
            dto.maximumTemperatureC = maximum > 150 ? maximum / 10.0 : maximum
        }
        dto.isAuthenticAccessory = row.int("is_authentic_accessory")
        dto.originalBatteryStatus = row.int("original_battery_status")
        dto.batterySerialChanged = row.int("battery_serial_changed")
        dto.batteryServiceFlags = row.int("battery_service_flags")
        dto.serviceOption = row.int("service_option")
        dto.batteryResetPending = row.bool("battery_reset_pending") ?? false
        dto.hasEnduranceAnalysis = row.bool("has_endurance_analysis") ?? false
        dto.rawLineJSON = row.string("raw_line")
        dto.extraAttributesJSON = row.unknownColumnsJSON(known: BatteryColumns.known)

        if let rawMD5 = row.string("file_md5") {
            let trimmed = rawMD5.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.count == 64 {
                dto.legacySHA256 = trimmed
            } else if trimmed.count == 32 {
                dto.fileMD5 = trimmed
            } else if !trimmed.isEmpty {
                dto.extraAttributesJSON = mergeExtra(
                    dto.extraAttributesJSON,
                    additions: ["file_md5": trimmed]
                )
            }
        }

        if let rawBatteryExtra = row.string("batteryxxdata"), !rawBatteryExtra.isEmpty {
            dto.batteryExtraDataJSON = rawBatteryExtra
            applyBatteryExtraData(rawBatteryExtra, to: &dto)
        }

        if dto.resolvedDesignCapacity == nil, deviceKind == .watch {
            if let ncc = dto.nominalChargeCapacity, let health = dto.healthPercentage, health > 0 {
                dto.resolvedDesignCapacity = ncc / (health / 100.0)
            }
        }

        if dto.healthPercentage == nil {
            dto.healthPercentage = dto.computedHealthPercentage
        }

        return dto
    }

    /// 展开 batteryxxdata 的 26 个键；主列已有值时以主列为准。
    private static func applyBatteryExtraData(_ raw: String, to dto: inout BatteryRecordDTO) {
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else { return }

        func int(_ key: String) -> Int? {
            if let value = dictionary[key] as? Int { return value }
            if let value = dictionary[key] as? Double { return Int(value) }
            if let value = dictionary[key] as? String { return Int(value) }
            return nil
        }

        if dto.appleRawMaxCapacity == nil { dto.appleRawMaxCapacity = int("last_value_AppleRawMaxCapacity") }
        if dto.nominalChargeCapacity == nil { dto.nominalChargeCapacity = int("last_value_NominalChargeCapacity").map(Double.init) }
        if dto.nccMin == nil { dto.nccMin = int("last_value_NCCMin").map(Double.init) }
        if dto.maximumFCC == nil { dto.maximumFCC = int("last_value_MaximumFCC") }
        if dto.minimumFCC == nil { dto.minimumFCC = int("last_value_MinimumFCC") }
        if dto.qmaxCell0 == nil { dto.qmaxCell0 = int("last_value_QmaxCell0") }
        if dto.maximumQmax == nil { dto.maximumQmax = int("last_value_MaximumQmax") }
        if dto.minimumQmax == nil { dto.minimumQmax = int("last_value_MinimumQmax") }
        if dto.minimumTemperatureC == nil, let value = int("last_value_MinimumTemperature") {
            dto.minimumTemperatureC = Double(value) / 10.0
        }
        if dto.maximumTemperatureC == nil, let value = int("last_value_MaximumTemperature") {
            dto.maximumTemperatureC = Double(value) / 10.0
        }
        if dto.averageTemperatureC == nil, let value = int("last_value_AverageTemperature") {
            dto.averageTemperatureC = Double(value)
        }
        if dto.maximumPackVoltageMV == nil { dto.maximumPackVoltageMV = int("last_value_MaximumPackVoltage") }
        if dto.minimumPackVoltageMV == nil { dto.minimumPackVoltageMV = int("last_value_MinimumPackVoltage") }
        if dto.maximumChargeCurrentMA == nil, let value = int("last_value_MaximumChargeCurrent") {
            dto.maximumChargeCurrentMA = abs(value)
        }
        if dto.maximumDischargeCurrentMA == nil, let value = int("last_value_MaximumDischargeCurrent") {
            dto.maximumDischargeCurrentMA = abs(value)
        }
        if dto.dailyMaxSoc == nil { dto.dailyMaxSoc = int("last_value_DailyMaxSoc").map(Double.init) }
        if dto.dailyMinSoc == nil { dto.dailyMinSoc = int("last_value_DailyMinSoc").map(Double.init) }
        if dto.cycleCount == nil { dto.cycleCount = int("last_value_CycleCount") }
        if dto.totalOperatingTimeHours == nil { dto.totalOperatingTimeHours = int("last_value_TotalOperatingTime").map(Double.init) }
        if dto.batteryHealthMetric == nil { dto.batteryHealthMetric = int("last_value_BatteryHealthMetric") }
        if dto.batterySerialChanged == nil { dto.batterySerialChanged = int("last_value_BatterySerialChanged") }
        if dto.serviceOption == nil { dto.serviceOption = int("last_value_ServiceOption") }
        if dto.batteryServiceFlags == nil { dto.batteryServiceFlags = int("last_value_batteryServiceFlags") }
        if dto.maximumCapacityPercent == nil { dto.maximumCapacityPercent = int("last_value_MaximumCapacityPercent").map(Double.init) }

        if let dofu = int("last_value_DOFU") {
            dto.rawDofuValue = dofu
            if dofu > 1_000_000_000 {
                dto.dofuTimestamp = Date(timeIntervalSince1970: TimeInterval(dofu))
            }
        }
        if let update = int("last_value_UpdateTime"), update > 1_000_000_000 {
            dto.updateTime = Date(timeIntervalSince1970: TimeInterval(update))
        }
        dto.legacyDecayStabilityGrade = int("derived_value_DecayStabilityGrade")
        dto.legacyCellConsistencyGrade = int("derived_value_CellConsistencyGrade")
        dto.legacyFCCFluctuationAmplitude = int("derived_value_FCCFluctuationAmplitude")
        dto.legacyQmaxDispersion = int("derived_value_QmaxDispersion")
    }

    // MARK: - endurance_analysis

    private static func mapPhoneEnduranceRow(_ row: Row) -> PhoneEnduranceDTO {
        var dto = PhoneEnduranceDTO()
        dto.sourceKind = row.string("source_kind") ?? "legacy"
        dto.fileName = row.string("file_name") ?? ""
        dto.analysisDate = row.dateText("analysis_date") ?? .distantPast
        dto.createdAt = row.dateText("created_at")
        dto.updatedAt = row.dateText("updated_at")
        dto.score = row.int("score")
        dto.grade = row.string("grade")
        dto.briefDescription = row.string("brief_description")
        dto.reasonSummary = row.string("reason_summary")
        dto.reasonItemsJSON = row.string("reason_items_json")
        dto.isScoreAvailable = row.bool("is_score_available") ?? false
        dto.screenOnUnpluggedHours = row.double("screen_on_unplugged_hours")
        dto.screenOnChargingHours = row.double("screen_on_charging_hours")
        dto.totalScreenOnHours = row.double("total_screen_on_hours")
        dto.screenOnDisplayText = row.string("screen_on_display_text")
        dto.totalDurationHours = row.double("total_duration_hours")
        dto.standbyUnpluggedHours = row.double("standby_unplugged_hours")
        dto.backgroundUnpluggedHours = row.double("background_unplugged_hours")
        dto.deepStandbyUnpluggedHours = row.double("deep_standby_unplugged_hours")
        dto.screenOffChargingHours = row.double("screen_off_charging_hours")
        dto.pluggedIdleHours = row.double("plugged_idle_hours")
        dto.chargingHoursTotal = row.double("charging_hours_total")
        dto.screenOnUnpluggedPowerIndex = row.double("screen_on_unplugged_power_index")
        dto.standbyPowerIndex = row.double("standby_power_index")
        dto.backgroundPowerIndex = row.double("background_power_index")
        dto.deepStandbyPowerIndex = row.double("deep_standby_power_index")
        dto.screenOffChargingPowerIndex = row.double("screen_off_charging_power_index")
        dto.screenOnChargingPowerIndex = row.double("screen_on_charging_power_index")
        dto.pluggedIdlePowerIndex = row.double("plugged_idle_power_index")
        dto.wifiPrimarySeconds = row.double("wifi_primary_seconds")
        dto.cellularPrimarySeconds = row.double("cellular_primary_seconds")
        dto.unknownPrimarySeconds = row.double("unknown_primary_seconds")
        dto.hasPrimaryNetworkMetrics = row.bool("has_primary_network_metrics") ?? false
        dto.bluetoothConnectedHours = row.double("bluetooth_connected_hours")
        dto.hasBluetoothMetrics = row.bool("has_bluetooth_metrics") ?? false
        dto.lowPowerOnHours = row.double("low_power_on_hours")
        dto.lowPowerToggleCount = row.int("low_power_toggle_count")
        dto.optimizedChargingEnabled = row.bool("optimized_charging_enabled") ?? false
        dto.optimizedChargingEngagedCount = row.int("optimized_charging_engaged_count")
        dto.optimizedChargingIdleHours = row.double("optimized_charging_idle_hours")
        dto.smartChargingEnabled = row.bool("smart_charging_enabled") ?? false
        dto.smartChargingEngagedCount = row.int("smart_charging_engaged_count")
        dto.smartChargingChargeLimited = row.bool("smart_charging_charge_limited") ?? false
        dto.wirelessScreenOnSeconds = row.double("wireless_screen_on_seconds")
        dto.wirelessScreenOffSeconds = row.double("wireless_screen_off_seconds")
        dto.wirelessTotalSeconds = row.double("wireless_total_seconds")
        dto.hasWirelessUsageMetrics = row.bool("has_wireless_usage_metrics") ?? false
        dto.unpluggedTotalDurationSeconds = row.double("unplugged_total_duration_seconds")
        dto.unpluggedCount = row.int("unplugged_count")
        dto.hasUnpluggedMetrics = row.bool("has_unplugged_metrics") ?? false
        dto.topCategory1 = row.string("top_category1")
        dto.topCategory2 = row.string("top_category2")
        dto.topCategory3 = row.string("top_category3")
        dto.highEngagementCategory1 = row.string("high_engagement_category1")
        dto.highEngagementCategory2 = row.string("high_engagement_category2")
        dto.totalChargeInEnergy = row.double("total_charge_in_energy")
        dto.totalDischargeEnergy = row.double("total_discharge_energy")
        dto.backgroundWakeEventCount = row.int("background_wake_event_count")
        dto.screenOnStateChangeCount = row.int("screen_on_state_change_count")
        dto.slowChargingReasonCode = row.int("slow_charging_reason_code")
        dto.hasSlowCharging = row.bool("has_slow_charging") ?? false
        dto.extraAttributesJSON = row.unknownColumnsJSON(known: PhoneEnduranceColumns.known)
        return dto
    }

    // MARK: - bt_xuhang

    private static func mapScreenOnRow(_ row: Row) -> ScreenOnEnduranceDTO {
        var dto = ScreenOnEnduranceDTO()
        dto.fileName = row.string("file_name") ?? ""
        dto.analysisDate = row.dateText("analysis_date") ?? .distantPast
        dto.screenOnUnpluggedHours = row.double("screen_on_unplugged_hours") ?? 0
        dto.sourceKind = row.string("source_kind") ?? "legacy"
        dto.updatedAt = row.dateText("updated_at") ?? .distantPast
        if let payload = row.string("payload"), !payload.isEmpty {
            dto.payloadJSON = payload
            if let data = payload.data(using: .utf8),
               let object = try? JSONSerialization.jsonObject(with: data),
               let dictionary = object as? [String: Any] {
                dto.screenOnChargingHours = number(dictionary["screenOnChargingHours"])
                dto.screenOnUnpluggedPowerIndex = number(dictionary["screenOnUnpluggedPowerIndex"])
                dto.totalDurationHours = number(dictionary["totalDurationHours"])
                dto.summaryNotes = dictionary["summaryNotes"] as? String
            }
        }
        return dto
    }

    // MARK: - watch_endurance_analysis

    private static func mapWatchEnduranceRow(_ row: Row) -> WatchEnduranceDTO {
        var dto = WatchEnduranceDTO()
        dto.fileName = row.string("file_name") ?? ""
        dto.analysisDate = row.dateText("analysis_date") ?? .distantPast
        dto.createdAt = row.dateText("created_at")
        dto.updatedAt = row.dateText("updated_at")
        dto.osVersion = row.string("os_version")
        dto.unpluggedDurationSeconds = row.double("unplugged_duration_seconds")
        dto.screenOnSeconds = row.double("screen_on_seconds")
        dto.screenOnCount = row.int("screen_on_count")
        dto.wristActiveSeconds = row.double("wrist_active_seconds")
        dto.backgroundWakeSeconds = row.double("background_wake_seconds")
        dto.deepStandbySeconds = row.double("deep_standby_seconds")
        dto.magneticChargingSeconds = row.double("magnetic_charging_seconds")
        dto.bluetoothConnectedSeconds = row.double("bluetooth_connected_seconds")
        dto.batteryHealthPercent = row.double("battery_health_percent")
        dto.cycleCount = row.int("cycle_count")
        dto.payloadJSON = row.string("payload_json")

        if let payload = dto.payloadJSON, let data = payload.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let dictionary = object as? [String: Any] {
            if let inductive = dictionary["inductiveCharging"] as? [String: Any] {
                dto.avgRectifierCurrentMA = number(inductive["averageRectifierCurrentMA"])
                dto.avgRectifierVoltageV = number(inductive["averageRectifierVoltageV"])
                dto.estimatedRectifierPowerW = number(inductive["estimatedRectifierPowerW"])
                dto.magneticChargingSampleCount = number(inductive["sampleCount"]).map { Int($0) }
            }
            if let histogram = dictionary["rawHistogram"] as? [String: Any] {
                dto.lowPowerSeconds = number(histogram["lowPowerSeconds"]).map { Int($0) }
                dto.lowPowerToggleCount = number(histogram["lowPowerToggleCount"]).map { Int($0) }
            }
            if dto.bluetoothConnectedSeconds == nil,
               let connectivity = dictionary["connectivity"] as? [String: Any] {
                dto.bluetoothConnectedSeconds = number(connectivity["bluetoothConnectedSeconds"])
            }
            if dto.unpluggedDurationSeconds == nil,
               let energy = dictionary["unpluggedEnergy"] as? [String: Any] {
                dto.unpluggedDurationSeconds = number(energy["totalDurationSeconds"])
            }
        }
        return dto
    }

    // MARK: - hang_data_file / hang_data

    private static func mapHangFileRow(_ row: Row) -> HangTraceFileDTO {
        var dto = HangTraceFileDTO()
        dto.fileName = row.string("file_name") ?? ""
        dto.hasHangTracerData = row.bool("has_hang_tracer_data") ?? false
        dto.recordCount = row.int("record_count") ?? 0
        dto.groupedPayloadJSON = row.string("grouped_payload") ?? "[]"
        dto.payloadJSON = row.string("payload") ?? "[]"
        dto.updatedAt = row.dateText("updated_at") ?? .distantPast
        return dto
    }

    private static func mapHangEventRow(_ row: Row) -> HangTraceEventDTO? {
        var dto = HangTraceEventDTO()
        dto.bundleID = row.string("bundle_id")
        dto.appName = row.string("app_name")
        dto.hangType = row.string("hang_type")
        dto.thermalPressureLevel = row.string("thermal_pressure_level")
        dto.bucketedDuration = row.string("bucketed_duration")
        dto.timestampText = row.string("timestamp")
        dto.analysisDate = row.dateNumber("analysis_date") ?? .distantPast
        let epoch = Int(dto.analysisDate.timeIntervalSince1970)
        let timestamp = dto.timestampText ?? ""
        dto.uniqueKey = "\(dto.bundleID ?? "")|\(dto.hangType ?? "")|\(epoch)|\(timestamp)"
        return dto
    }

    // MARK: - health_history

    private static func mapHealthSnapshotRow(_ row: Row) -> HealthHistoryDTO {
        var dto = HealthHistoryDTO()
        dto.fileName = row.string("file_name")
        dto.healthPercentage = row.double("health_percentage")
        dto.cycleCount = row.int("cycle_count")
        dto.analysisDate = row.dateText("analysis_date")
        return dto
    }

    // MARK: - charge power

    private static func mapChargeSessionRow(_ row: Row) -> ChargePowerSessionDTO {
        var dto = ChargePowerSessionDTO()
        dto.sessionID = row.string("session_id") ?? ""
        dto.deviceID = row.string("device_id")
        dto.modelIdentifier = row.string("model_identifier")
        dto.modelName = row.string("model_name")
        dto.maxWiredW = row.double("max_wired_w")
        dto.startTime = row.dateText("start_time") ?? .distantPast
        dto.endTime = row.dateText("end_time")
        dto.isCompleted = row.bool("is_completed") ?? false
        return dto
    }

    private static func mapChargeSampleRow(_ row: Row) -> ChargePowerSampleDTO {
        var dto = ChargePowerSampleDTO()
        dto.sessionID = row.string("session_id") ?? ""
        dto.timestamp = row.dateText("timestamp") ?? .distantPast
        dto.batteryLevel = row.double("battery_level") ?? 0
        dto.rawW = row.double("raw_w")
        dto.adjustedW = row.double("adjusted_w")
        dto.smoothedW = row.double("smoothed_w")
        dto.avg5minW = row.double("avg5min_w")
        dto.confidence = row.double("confidence")
        return dto
    }

    private static func mapChargeHistoryRow(_ row: Row) -> ChargePowerHistoryDTO {
        var dto = ChargePowerHistoryDTO()
        dto.historyID = row.string("history_id") ?? ""
        dto.startTime = row.dateText("start_time") ?? .distantPast
        dto.endTime = row.dateText("end_time") ?? .distantPast
        dto.durationSeconds = row.double("duration_seconds") ?? 0
        dto.peakPowerW = row.double("peak_power_w") ?? 0
        dto.startLevel = row.double("start_level")
        dto.endLevel = row.double("end_level")
        dto.segmentPayloadJSON = row.string("segment_payload") ?? "{}"
        dto.createdAt = row.dateText("created_at") ?? .distantPast
        return dto
    }

    // MARK: - battery_manual_reset_state / file_colors

    private static func mapManualResetRow(_ row: Row) -> ManualResetBaselineDTO {
        var dto = ManualResetBaselineDTO()
        dto.resetAt = row.dateNumber("reset_at") ?? .distantPast
        dto.overviewModelName = row.string("overview_model_name")
        dto.overviewStartDate = row.dateNumber("overview_start_date") ?? .distantPast
        dto.overviewEndDate = row.dateNumber("overview_end_date") ?? .distantPast
        dto.overviewFileCount = row.int("overview_file_count") ?? 0
        dto.overviewStartHealth = row.double("overview_start_health") ?? 0
        dto.overviewEndHealth = row.double("overview_end_health") ?? 0
        dto.overviewPercentile = row.double("overview_percentile")
        dto.overviewRankedAt = row.dateNumber("overview_ranked_at")
        return dto
    }

    private static func mapFileColorRow(_ row: Row) -> FileColorTagDTO {
        var dto = FileColorTagDTO()
        dto.fileName = row.string("file_name") ?? ""
        dto.hue = clamp01(row.double("hue") ?? 0)
        dto.saturation = clamp01(row.double("saturation") ?? 0)
        dto.brightness = clamp01(row.double("brightness") ?? 0)
        dto.note = row.string("note")
        return dto
    }

    // MARK: - helpers

    private static func clamp01(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }

    private static func mergeExtra(_ existing: String?, additions: [String: Any]) -> String? {
        var dictionary: [String: Any] = [:]
        if let existing, let data = existing.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let parsed = object as? [String: Any] {
            dictionary = parsed
        }
        for (key, value) in additions {
            dictionary[key] = value
        }
        guard !dictionary.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: dictionary, options: [.sortedKeys]) else {
            return existing
        }
        return String(data: data, encoding: .utf8)
    }
}

// MARK: - Row helper

private struct Row {
    let values: [String: SQLiteValue]

    func string(_ key: String) -> String? {
        guard let value = values[key], !value.isNull else { return nil }
        let text = value.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let text, !text.isEmpty, text.lowercased() != "null" else { return nil }
        return text
    }

    func double(_ key: String) -> Double? {
        guard let value = values[key], !value.isNull else { return nil }
        return value.doubleValue
    }

    func int(_ key: String) -> Int? {
        guard let value = values[key], !value.isNull else { return nil }
        return value.intValue
    }

    func bool(_ key: String) -> Bool? {
        guard let value = values[key], !value.isNull else { return nil }
        return value.boolValue
    }

    func dateText(_ key: String) -> Date? {
        FlexibleDateParser.date(fromLegacyText: string(key))
    }

    func dateNumber(_ key: String) -> Date? {
        FlexibleDateParser.date(fromLegacyNumber: double(key))
    }

    func unknownColumnsJSON(known: Set<String>) -> String? {
        var extras: [String: Any] = [:]
        for (key, value) in values where !known.contains(key) {
            switch value {
            case .null:
                continue
            case .integer(let number):
                extras[key] = number
            case .real(let number):
                extras[key] = number
            case .text(let text):
                extras[key] = text
            case .blob(let data):
                extras[key] = data.base64EncodedString()
            }
        }
        guard !extras.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: extras, options: [.sortedKeys]) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }
}

// MARK: - 已知列清单（用于识别未知列）

private enum BatteryColumns {
    static let known: Set<String> = [
        "id", "file_name", "nominal_charge_capacity", "ncc_min", "average_temperature",
        "cycle_count", "total_operating_time", "system_version", "analysis_date",
        "maximum_temperature", "is_authentic_accessory", "file_url", "file_md5",
        "hardware_identifier", "device_model_name", "device_id", "source_device_key",
        "maximum_capacity_percent", "original_battery_status", "battery_serial_changed",
        "battery_service_flags", "service_option", "daily_min_soc", "raw_line",
        "batteryxxdata", "health_percentage", "battery_reset_pending", "product_sku_suffix",
        "product_market", "resolved_design_capacity", "capacity_profile_version",
        "capacity_profile_source", "model_identity_source", "has_endurance_analysis"
    ]
}

private enum PhoneEnduranceColumns {
    static let known: Set<String> = [
        "id", "file_name", "analysis_date", "created_at", "updated_at",
        "score", "grade", "brief_description", "reason_summary", "reason_items_json", "is_score_available",
        "screen_on_unplugged_hours", "screen_on_charging_hours", "total_screen_on_hours", "screen_on_display_text",
        "total_duration_hours", "standby_unplugged_hours", "background_unplugged_hours",
        "deep_standby_unplugged_hours", "screen_off_charging_hours", "plugged_idle_hours", "charging_hours_total",
        "screen_on_unplugged_power_index", "standby_power_index", "background_power_index",
        "deep_standby_power_index", "screen_off_charging_power_index", "screen_on_charging_power_index",
        "plugged_idle_power_index",
        "wifi_primary_seconds", "cellular_primary_seconds", "unknown_primary_seconds", "has_primary_network_metrics",
        "bluetooth_connected_hours", "has_bluetooth_metrics", "low_power_on_hours", "low_power_toggle_count",
        "optimized_charging_enabled", "optimized_charging_engaged_count", "optimized_charging_idle_hours",
        "smart_charging_enabled", "smart_charging_engaged_count", "smart_charging_charge_limited",
        "wireless_screen_on_seconds", "wireless_screen_off_seconds", "wireless_total_seconds",
        "has_wireless_usage_metrics", "unplugged_total_duration_seconds", "unplugged_count", "has_unplugged_metrics",
        "top_category1", "top_category2", "top_category3", "high_engagement_category1", "high_engagement_category2",
        "total_charge_in_energy", "total_discharge_energy", "background_wake_event_count",
        "screen_on_state_change_count", "slow_charging_reason_code", "has_slow_charging", "source_kind"
    ]
}
