#if DEBUG
import Foundation
import SwiftData
import WBatteryShared

/// 仅用于模拟器/预览的演示数据（需显式传入 -WBDemoSeed 启动参数）。
@MainActor
enum DemoDataSeeder {
    static func seedIfRequested(context: ModelContext) {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-WBDemoSeed") else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<BatteryRecord>())) ?? 0
        guard existing == 0 else { return }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        func date(_ day: Int, month: Int = 12) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
        }

        for index in 0..<30 {
            var dto = BatteryRecordDTO()
            dto.deviceKind = .iphone
            let day = index + 1
            dto.fileName = String(format: "Analytics-2026-12-%02d-080012.ips.ca.synced", day)
            dto.analysisDate = date(day)
            dto.systemVersion = "iPhone OS 27.2.1 (24B156)"
            dto.hardwareIdentifier = "iPhone18,3"
            dto.deviceModelName = "iPhone 17"
            dto.nominalChargeCapacity = 3725 + Double(index % 7) * 2
            dto.resolvedDesignCapacity = 3692
            dto.healthPercentage = (dto.nominalChargeCapacity ?? 0) / 3692 * 100
            dto.maximumCapacityPercent = 102
            dto.cycleCount = 160 + index
            dto.totalOperatingTimeHours = 3000 + Double(index) * 3
            dto.dailyMinSoc = 42
            dto.dailyMaxSoc = 88
            dto.averageTemperatureC = 27 + Double(index % 4)
            dto.minimumTemperatureC = day >= 26 ? 5.1 : (day >= 15 ? 12.3 : 16.8)
            dto.maximumTemperatureC = 46 + Double(index % 5)
            dto.batteryServiceFlags = 4
            dto.originalBatteryStatus = 0
            dto.batterySerialChanged = 0
            dto.serviceOption = 0
            dto.appleRawMaxCapacity = 3782
            dto.maximumFCC = 3793
            dto.minimumFCC = day >= 26 ? 1514 : (day >= 15 ? 3059 : 3404)
            dto.qmaxCell0 = 3862
            dto.maximumQmax = 3863
            dto.minimumQmax = 3805
            dto.maximumPackVoltageMV = 4496
            dto.minimumPackVoltageMV = 3219
            dto.maximumChargeCurrentMA = 6090
            dto.maximumDischargeCurrentMA = 6661
            dto.batteryHealthMetric = 88
            dto.dofuTimestamp = date(1, month: 11)
            dto.updateTime = date(day)
            dto.legacyDecayStabilityGrade = 0
            dto.legacyCellConsistencyGrade = 2
            dto.legacyFCCFluctuationAmplitude = 2279
            dto.legacyQmaxDispersion = 58
            dto.hasEnduranceAnalysis = true
            context.insert(BatteryRecord(dto: dto))
        }

        for index in 0..<23 {
            var dto = BatteryRecordDTO()
            dto.deviceKind = .watch
            dto.fileName = String(format: "Analytics-2026-12-%02d-000754.0003.ips.ca.synced", index + 1)
            dto.analysisDate = date(index + 1)
            dto.systemVersion = "Watch OS 26.6 (23U67)"
            dto.hardwareIdentifier = "iPhone18,3"
            dto.deviceModelName = "iPhone 17"
            dto.nominalChargeCapacity = 274 + Double(index % 3)
            dto.resolvedDesignCapacity = 284
            dto.healthPercentage = (dto.nominalChargeCapacity ?? 0) / 284 * 100
            dto.maximumCapacityPercent = 96
            dto.cycleCount = 446 + index
            dto.minimumTemperatureC = 23
            dto.averageTemperatureC = 26
            dto.maximumTemperatureC = 41
            dto.batteryServiceFlags = 3
            dto.batterySerialChanged = 0
            dto.serviceOption = 0
            dto.appleRawMaxCapacity = 273
            dto.qmaxCell0 = 297
            dto.minimumFCC = 0
            dto.maximumFCC = 0
            dto.legacyQmaxDispersion = 37
            dto.legacyCellConsistencyGrade = 2
            dto.hasEnduranceAnalysis = true
            context.insert(BatteryRecord(dto: dto))
        }

        for index in 0..<12 {
            var dto = PhoneEnduranceDTO()
            dto.fileName = String(format: "Analytics-2026-12-%02d-080012.ips.ca.synced", 19 + index)
            dto.analysisDate = date(19 + index)
            dto.score = 74 + index % 6
            dto.grade = index % 2 == 0 ? "B" : "A"
            dto.briefDescription = "整体续航表现中等偏上"
            dto.reasonSummary = "亮屏耗电略高于近 30 天均值，待机表现稳定"
            dto.reasonItemsJSON = "[{\"delta\":-6,\"title\":\"亮屏耗电偏高\",\"detail\":\"亮屏未充 6.45 小时，功耗指数 1.12\"},{\"delta\":3,\"title\":\"深度待机优秀\",\"detail\":\"深度待机占比 48%\"},{\"delta\":-2,\"title\":\"后台唤醒偏多\",\"detail\":\"340 次后台唤醒\"}]"
            dto.isScoreAvailable = true
            dto.screenOnUnpluggedHours = 6.45
            dto.screenOnChargingHours = 1.2
            dto.totalScreenOnHours = 7.65
            dto.screenOnDisplayText = "7 小时 39 分"
            dto.totalDurationHours = 24
            dto.standbyUnpluggedHours = 9.1
            dto.backgroundUnpluggedHours = 2.4
            dto.deepStandbyUnpluggedHours = 11.5
            dto.screenOffChargingHours = 0.8
            dto.pluggedIdleHours = 2.0
            dto.chargingHoursTotal = 3.2
            dto.screenOnUnpluggedPowerIndex = 1.12
            dto.standbyPowerIndex = 0.42
            dto.backgroundPowerIndex = 0.51
            dto.deepStandbyPowerIndex = 0.18
            dto.screenOffChargingPowerIndex = 0.66
            dto.screenOnChargingPowerIndex = 1.31
            dto.pluggedIdlePowerIndex = 0.24
            dto.wifiPrimarySeconds = 43200
            dto.cellularPrimarySeconds = 28800
            dto.hasPrimaryNetworkMetrics = true
            dto.bluetoothConnectedHours = 3.4
            dto.hasBluetoothMetrics = true
            dto.lowPowerOnHours = 1.1
            dto.lowPowerToggleCount = 2
            dto.optimizedChargingEnabled = true
            dto.optimizedChargingEngagedCount = 1
            dto.smartChargingEnabled = true
            dto.wirelessScreenOnSeconds = 600
            dto.wirelessScreenOffSeconds = 1200
            dto.wirelessTotalSeconds = 1800
            dto.hasWirelessUsageMetrics = true
            dto.unpluggedTotalDurationSeconds = 61200
            dto.unpluggedCount = 3
            dto.hasUnpluggedMetrics = true
            dto.topCategory1 = "社交"
            dto.topCategory2 = "视频"
            dto.topCategory3 = "办公"
            dto.highEngagementCategory1 = "游戏"
            dto.highEngagementCategory2 = "摄影"
            dto.totalChargeInEnergy = 12.5
            dto.totalDischargeEnergy = 11.8
            dto.backgroundWakeEventCount = 340
            dto.screenOnStateChangeCount = 88
            context.insert(PhoneEnduranceRecord(dto: dto))

            var screenOn = ScreenOnEnduranceDTO()
            screenOn.fileName = dto.fileName
            screenOn.analysisDate = dto.analysisDate
            screenOn.screenOnUnpluggedHours = 5.8 + Double(index % 5) * 0.2
            screenOn.screenOnChargingHours = 0.9
            screenOn.screenOnUnpluggedPowerIndex = 1.05
            screenOn.totalDurationHours = 24
            screenOn.summaryNotes = index % 3 == 0 ? "视频类应用占比偏高" : nil
            screenOn.updatedAt = dto.analysisDate
            context.insert(ScreenOnEnduranceRecord(dto: screenOn))
        }

        for index in 0..<5 {
            var dto = WatchEnduranceDTO()
            dto.fileName = String(format: "Analytics-2026-12-%02d-000754.0003.ips.ca.synced", 19 + index)
            dto.analysisDate = date(19 + index)
            dto.osVersion = "Watch OS 26.6 (23U67)"
            dto.unpluggedDurationSeconds = 79200
            dto.screenOnSeconds = 5400
            dto.screenOnCount = 42
            dto.wristActiveSeconds = 7200
            dto.backgroundWakeSeconds = 3600
            dto.deepStandbySeconds = 18000
            dto.magneticChargingSeconds = 3600
            dto.bluetoothConnectedSeconds = 14400
            dto.batteryHealthPercent = 96.5
            dto.cycleCount = 468
            dto.avgRectifierCurrentMA = 420.5
            dto.avgRectifierVoltageV = 5.12
            dto.estimatedRectifierPowerW = 2.15
            dto.magneticChargingSampleCount = 360
            dto.lowPowerSeconds = 600
            dto.lowPowerToggleCount = 2
            dto.payloadJSON = Self.watchPayload(seed: index)
            context.insert(WatchEnduranceRecord(dto: dto))
        }

        for index in 0..<4 {
            var snapshot = HealthHistoryDTO()
            snapshot.fileName = String(format: "Analytics-2026-12-%02d-080012.ips.ca.synced", 5 + index * 7)
            snapshot.healthPercentage = 100.6 + Double(index) * 0.2
            snapshot.cycleCount = 165 + index * 8
            snapshot.analysisDate = date(5 + index * 7)
            context.insert(HealthHistorySnapshot(dto: snapshot))
        }

        var session = ChargePowerSessionDTO()
        session.sessionID = "demo-session"
        session.modelName = "iPhone 17"
        session.maxWiredW = 27
        session.startTime = date(30).addingTimeInterval(3600)
        session.endTime = date(30).addingTimeInterval(7200)
        session.isCompleted = true
        session.samples = (0..<24).map { index in
            var sample = ChargePowerSampleDTO()
            sample.sessionID = "demo-session"
            sample.timestamp = date(30).addingTimeInterval(Double(index) * 150)
            sample.batteryLevel = Double(20 + index * 2)
            sample.rawW = 18 + Double(index % 6)
            sample.adjustedW = 20 + Double(index % 5)
            sample.smoothedW = 21 + Double(index % 4)
            sample.avg5minW = 20 + Double(index % 3)
            sample.confidence = 0.9
            return sample
        }
        ModelWriter.upsert(session, context: context)

        var hangFile = HangTraceFileDTO()
        hangFile.fileName = "Analytics-2026-12-30-080012.ips.ca.synced"
        hangFile.hasHangTracerData = false
        hangFile.recordCount = 0
        hangFile.updatedAt = date(30)
        context.insert(HangTraceFileRecord(dto: hangFile))

        context.insert(
            FileColorTag(
                fileName: "Analytics-2026-12-26-080012.ips.ca.synced",
                hue: 0.55,
                saturation: 0.8,
                brightness: 0.9,
                note: "冬季低温"
            )
        )

        try? context.save()
        BatchImportEngine.recalculateStability(context: context)
    }

    /// 生成一份用于本地验证导入弹窗的 .ips 夹具（仅 DEBUG）。
    static func makeDemoImportFile() -> URL? {
        let header: [String: Any] = [
            "bug_type": "211",
            "os_version": "iPhone OS 27.2.1 (24B156)",
            "timestamp": "2026-12-30 08:00:12.00 +0800",
            "name": "Analytics"
        ]
        let battery: [String: Any] = [
            "name": "BatteryConfigValueHistogramFinal_V2",
            "uuid": "DEMO-BATTERY",
            "message": [
                "last_value_NominalChargeCapacity": 3736,
                "last_value_CycleCount": 189,
                "last_value_MinimumFCC": 1514,
                "last_value_MaximumFCC": 3793,
                "last_value_MinimumTemperature": 51,
                "last_value_MaximumTemperature": 501,
                "last_value_AverageTemperature": 30,
                "last_value_MaximumDischargeCurrent": -6661,
                "last_value_UpdateTime": 1798569487,
                "last_value_AppleRawMaxCapacity": 3782,
                "last_value_QmaxCell0": 3862,
                "derived_value_FCCFluctuationAmplitude": 2279,
                "derived_value_QmaxDispersion": 58
            ]
        ]
        var lines: [String] = []
        for object in [header, battery] {
            guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
                  let line = String(data: data, encoding: .utf8) else { return nil }
            lines.append(line)
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("wbattery-demo-import", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("Analytics-2026-12-30-080012.ips.ca.synced")
        do {
            try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private static func watchPayload(seed: Int) -> String {
        var segments: [[String: Any]] = []
        for index in 0..<96 {
            var segment: [String: Any] = [:]
            segment["id"] = "seg-\(index)"
            segment["index"] = index
            segment["timeLabel"] = String(format: "%02d:%02d", index / 4, (index % 4) * 15)
            segment["screenOnSeconds"] = index % 7 == 0 ? 150 : 25
            segment["wakeSeconds"] = index % 5 == 0 ? 70 : 12
            segment["audioSeconds"] = 0
            segment["totalActiveSeconds"] = index % 7 == 0 ? 220 : 37
            segments.append(segment)
        }
        var chargingSegments: [[String: Any]] = []
        for index in 0..<96 {
            var segment: [String: Any] = [:]
            segment["id"] = "charge-\(index)"
            segment["index"] = index
            segment["startTimeLabel"] = String(format: "%02d:%02d", index / 4, (index % 4) * 15)
            segment["endTimeLabel"] = "—"
            segment["batteryLevel"] = min(100, 40 + index / 2)
            segment["isCharging"] = index >= 80 ? 1 : 0
            segment["isConnected"] = 1
            chargingSegments.append(segment)
        }
        let payload: [String: Any] = [
            "activeDurations": [
                "recordedSegmentCount": 96,
                "totalActiveSeconds": 5400,
                "totalScreenOnSeconds": 5400,
                "totalWakeSeconds": 1200,
                "segments": segments,
                "topSegments": []
            ],
            "charging": [
                "totalChargingSeconds": 3600,
                "segments": chargingSegments,
                "sessions": [["id": "s\(seed)", "startTimeLabel": "20:00", "endTimeLabel": "21:00",
                              "startBatteryLevel": 40, "endBatteryLevel": 80, "segmentCount": 4]]
            ]
        ]
        let data = try? JSONSerialization.data(withJSONObject: payload)
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}
#endif
