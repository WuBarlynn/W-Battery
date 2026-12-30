import Foundation
import SwiftData
import SQLite3
import Testing
import WBatteryShared
@testable import WBattery

@MainActor
@Suite("App 数据层与导入管线")
struct AppImportTests {
    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: BatteryRecord.self,
            PhoneEnduranceRecord.self,
            ScreenOnEnduranceRecord.self,
            WatchEnduranceRecord.self,
            HangTraceFileRecord.self,
            HangTraceEvent.self,
            HealthHistorySnapshot.self,
            ChargePowerSession.self,
            ChargePowerSample.self,
            ChargePowerHistory.self,
            ManualResetBaseline.self,
            FileColorTag.self,
            ImportBatch.self,
            ImportedFile.self,
            configurations: configuration
        )
    }

    private func makeIPSFixure(in directory: URL) throws -> URL {
        let header: [String: Any] = [
            "bug_type": "211",
            "os_version": "iPhone OS 27.2.1 (24B156)",
            "timestamp": "2026-12-30 08:00:12.00 +0800",
            "name": "Analytics",
            "product": "iPhone16,1"
        ]
        let battery: [String: Any] = [
            "name": "BatteryConfigValueHistogramFinal_V2",
            "uuid": "UUID-BATTERY",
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
            let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
            lines.append(String(data: data, encoding: .utf8)!)
        }
        let url = directory.appendingPathComponent("Analytics-2026-12-30-080012.ips.ca.synced")
        try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test("DTO 映射为 SwiftData 模型且计算属性正确")
    func batteryRecordMapping() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        var dto = BatteryRecordDTO()
        dto.deviceKind = .iphone
        dto.fileName = "Analytics-2026-12-30-080012.ips.ca.synced"
        dto.analysisDate = Date(timeIntervalSince1970: 1_798_560_000)
        dto.nominalChargeCapacity = 3736
        dto.resolvedDesignCapacity = 3692
        dto.cycleCount = 189
        dto.minimumTemperatureC = 5.1
        dto.minimumFCC = 1514
        dto.maximumFCC = 3793
        dto.legacyQmaxDispersion = 58
        dto.qmaxCell0 = 3862
        dto.legacyDecayStabilityGrade = 0
        dto.legacyFCCFluctuationAmplitude = 2279

        let record = ModelWriter.upsert(dto, context: context, batch: nil)
        #expect(record.compositeKey == "iphone|Analytics-2026-12-30-080012.ips.ca.synced")
        #expect(abs((record.resolvedHealthPercentage ?? 0) - 101.1917) < 0.01)
        #expect(record.stabilityPoint.minimumFCC == 1514)
        #expect(record.qmaxDispersionRatio != nil)
        #expect(record.hasThermalLockIn)

        // 同键二次写入应更新而不是新增
        dto.cycleCount = 190
        _ = ModelWriter.upsert(dto, context: context, batch: nil)
        let records = try context.fetch(FetchDescriptor<BatteryRecord>())
        #expect(records.count == 1)
        #expect(records.first?.cycleCount == 190)
    }

    @Test("续航原因拆解 JSON 解析")
    func enduranceReasonItems() throws {
        var dto = PhoneEnduranceDTO()
        dto.fileName = "Analytics-2026-12-30-080012.ips.ca.synced"
        dto.analysisDate = Date()
        dto.score = 78
        dto.grade = "B"
        dto.reasonItemsJSON = "[{\"delta\":-6,\"title\":\"亮屏耗电偏高\",\"detail\":\"高于均值\"}]"
        let record = PhoneEnduranceRecord(dto: dto)
        #expect(record.reasonItems.count == 1)
        #expect(record.reasonItems.first?.delta == -6)
    }

    @Test("端到端导入：写入记录、生成批次、二次导入判重")
    func batchImportEndToEnd() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("wbattery-app-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = try makeIPSFixure(in: directory)

        let engine = BatchImportEngine()
        await engine.stage(urls: [url], entryPoint: .filePicker, context: context)
        #expect(engine.stage == .ready)
        #expect(engine.pendingFiles.count == 1)
        #expect(engine.pendingFiles.first?.status == .parsedReady)
        #expect(engine.pendingFiles.first?.deviceKind == .iphone)

        let batchID = engine.commit(context: context)
        #expect(batchID != nil)

        let records = try context.fetch(FetchDescriptor<BatteryRecord>())
        #expect(records.count == 1)
        #expect(records.first?.cycleCount == 189)
        #expect(records.first?.cellStabilityRank != nil)
        // 原生日志通过 hardware identifier 补全机型与额定容量
        #expect(records.first?.hardwareIdentifier == "iPhone16,1")
        #expect(records.first?.deviceModelName == "iPhone 15 Pro")
        #expect(records.first?.effectiveDesignCapacity == 3274)
        #expect(records.first?.resolvedHealthPercentage != nil)

        // 无硬件标识时用系统健康度反推设计容量
        let fallback = BatteryCapacityCatalog.resolve(
            hardwareIdentifier: nil,
            modelName: nil,
            deviceKind: .iphone,
            ncc: 3400,
            maximumCapacityPercent: 85
        )
        #expect(fallback.designCapacity == 4000)
        #expect(fallback.source == "settings_percent")

        let batches = try context.fetch(FetchDescriptor<ImportBatch>())
        #expect(batches.count == 1)
        #expect(batches.first?.importedCount == 1)
        #expect(batches.first?.files.first?.status == .imported)
        #expect(batches.first?.files.first?.parsedRecordCount ?? 0 > 0)

        // 二次导入同一文件：自动切换覆盖模式，确认按钮仍可用，且写入不重复累加
        let secondEngine = BatchImportEngine()
        await secondEngine.stage(urls: [url], entryPoint: .filePicker, context: context)
        #expect(secondEngine.autoOverwriteApplied)
        #expect(secondEngine.pendingFiles.first?.status == .parsedReady)
        #expect(secondEngine.selectedRecordCount > 0)
        #expect(secondEngine.commit(context: context) != nil)
        #expect(try context.fetch(FetchDescriptor<BatteryRecord>()).count == 1)

        try? FileManager.default.removeItem(at: directory)
    }

    @Test("导入后重算低温异常标记")
    func stabilityRecalculation() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        let rows: [(Int, Int, Double, Int, Double)] = [
            (14, 3404, 16.8, 163, 3725),
            (15, 3059, 12.3, 165, 3726),
            (26, 1514, 5.1, 184, 3737),
            (30, 1514, 5.1, 189, 3736)
        ]
        for row in rows {
            var dto = BatteryRecordDTO()
            dto.deviceKind = .iphone
            let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: row.0))!
            dto.fileName = "Analytics-2026-12-\(row.0)-080012.ips.ca.synced"
            dto.analysisDate = date
            dto.minimumFCC = row.1
            dto.maximumFCC = 3793
            dto.minimumTemperatureC = row.2
            dto.cycleCount = row.3
            dto.nominalChargeCapacity = row.4
            dto.resolvedDesignCapacity = 3692
            ModelWriter.upsert(dto, context: context, batch: nil)
        }
        try context.save()
        BatchImportEngine.recalculateStability(context: context)

        let records = try context.fetch(
            FetchDescriptor<BatteryRecord>(sortBy: [SortDescriptor(\BatteryRecord.analysisDate)])
        )
        #expect(records.count == 4)
        #expect(records.filter { $0.isThermalFCCAnomaly }.count == 2)
        #expect(records.last?.cellStabilityRank == "S")
        #expect(records.last?.thermalAnomalyReason != nil)
    }

    @Test("SQLite 旧库经批量引擎导入并提交")
    func sqliteLegacyImport() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("wbattery-sqlite-e2e-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let databaseURL = directory.appendingPathComponent("BatteryData.sqlite")
        do {
            let database = try SQLiteDatabase(path: databaseURL.path, flags: SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE)
            try database.execute("PRAGMA user_version=19;")
            try database.execute("""
            CREATE TABLE battery_data (
                file_name TEXT UNIQUE, analysis_date TEXT, nominal_charge_capacity REAL,
                cycle_count INTEGER, health_percentage REAL, batteryxxdata TEXT
            );
            """)
            try database.execute("""
            INSERT INTO battery_data (file_name, analysis_date, nominal_charge_capacity, cycle_count, health_percentage, batteryxxdata)
            VALUES ('Analytics-2026-12-30-080012.ips.ca.synced', '1798560000.0', 3736, 189, 101.19,
                    '{"last_value_MinimumFCC":1514,"last_value_MaximumFCC":3793,"last_value_MinimumTemperature":51}');
            """)
        }

        let engine = BatchImportEngine()
        await engine.stage(urls: [databaseURL], entryPoint: .filePicker, context: context)
        #expect(engine.pendingFiles.count == 1)
        #expect(engine.pendingFiles.first?.status == .parsedReady)
        #expect(engine.selectedRecordCount == 1)

        let batchID = engine.commit(context: context)
        #expect(batchID != nil)

        let records = try context.fetch(FetchDescriptor<BatteryRecord>())
        #expect(records.count == 1)
        #expect(records.first?.cycleCount == 189)
        #expect(records.first?.minimumFCC == 1514)
        #expect(abs((records.first?.minimumTemperatureC ?? 0) - 5.1) < 0.001)

        // 二次导入同一旧库：自动开启覆盖，确认按钮保持可用
        let second = BatchImportEngine()
        await second.stage(urls: [databaseURL], entryPoint: .filePicker, context: context)
        #expect(second.autoOverwriteApplied)
        #expect(second.pendingFiles.first?.status == .parsedReady)
        #expect(second.selectedRecordCount == 1)
        #expect(second.commit(context: context) != nil)
        #expect(try context.fetch(FetchDescriptor<BatteryRecord>()).count == 1)

        try? FileManager.default.removeItem(at: directory)
    }
}