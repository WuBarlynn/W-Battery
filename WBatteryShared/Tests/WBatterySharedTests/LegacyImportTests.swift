import Foundation
import Testing
@testable import WBatteryShared

@Suite("T-01 / T-03 / T-09 / T-10 SQLite 13 表迁移")
struct LegacyImportTests {
    @Test("全表行数与设备归属")
    func rowCounts() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-counts")
        let urls = try Fixtures.makeLegacyDatabase(in: directory)
        let result = try LegacySQLiteImporter.importDatabase(
            sqliteURL: urls.sqlite,
            walURL: urls.wal,
            shmURL: urls.shm
        )

        #expect(result.integrityCheckPassed)
        #expect(result.databaseUserVersion == 19)
        #expect(result.batteryRecords.filter { $0.deviceKind == .iphone }.count == 3)
        #expect(result.batteryRecords.filter { $0.deviceKind == .watch }.count == 2)
        #expect(result.phoneEnduranceRecords.count == 2)
        #expect(result.screenOnRecords.count == 2)
        #expect(result.watchEnduranceRecords.count == 2)
        #expect(result.hangTraceFiles.count == 2)
        #expect(result.hangTraceEvents.count == 1)
        #expect(result.healthSnapshots.count == 1)
        #expect(result.chargePowerSessions.count == 1)
        #expect(result.chargePowerSessions.first?.samples.count == 2)
        #expect(result.chargePowerHistory.count == 1)
        #expect(result.manualResetBaseline != nil)
        #expect(result.fileColorTags.count == 1)
        #expect(result.rowCounts["battery_data"] == 3)
        #expect(result.rowCounts["watch_battery_data"] == 2)
    }

    @Test("T-03 温度与电流单位换算")
    func unitsAndSigns() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-units")
        let urls = try Fixtures.makeLegacyDatabase(in: directory)
        let result = try LegacySQLiteImporter.importDatabase(
            sqliteURL: urls.sqlite,
            walURL: urls.wal,
            shmURL: urls.shm
        )
        let record = try #require(result.batteryRecords.first { $0.fileName == "Analytics-2026-12-30-080012.ips.ca.synced" })

        #expect(abs((record.minimumTemperatureC ?? 0) - 5.1) < 0.001)
        #expect(abs((record.maximumTemperatureC ?? 0) - 50.1) < 0.001)
        #expect(abs((record.averageTemperatureC ?? 0) - 30.0) < 0.001)
        #expect(record.maximumDischargeCurrentMA == 6661)
        #expect(abs((record.healthPercentage ?? 0) - 101.19176598049837) < 0.0001)
        #expect(record.legacySHA256?.count == 64)
        #expect(record.fileMD5 == nil)
        #expect(record.minimumFCC == 1514)
        #expect(record.maximumFCC == 3793)
        #expect(record.legacyFCCFluctuationAmplitude == 2279)
        #expect(record.legacyDecayStabilityGrade == 0)
        #expect(record.qmaxDispersionRatio != nil)
    }

    @Test("Watch 记录健康度反推设计容量，且配对手机型号保留")
    func watchRecordMapping() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-watch")
        let urls = try Fixtures.makeLegacyDatabase(in: directory)
        let result = try LegacySQLiteImporter.importDatabase(
            sqliteURL: urls.sqlite,
            walURL: urls.wal,
            shmURL: urls.shm
        )
        let watch = try #require(result.batteryRecords.first { $0.deviceKind == .watch })
        #expect(watch.resolvedDesignCapacity != nil)
        if let design = watch.resolvedDesignCapacity {
            #expect(abs(design - 275.0 / 0.965) < 0.5)
        }
        #expect(watch.hardwareIdentifier == "iPhone18,3")
        #expect(watch.systemVersion == "Watch OS 26.6 (23U67)")
        #expect(watch.maximumFCC == 0)
    }

    @Test("Watch 续航 payload 展开磁吸充电与低电量字段")
    func watchEndurancePayload() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-watch-endurance")
        let urls = try Fixtures.makeLegacyDatabase(in: directory)
        let result = try LegacySQLiteImporter.importDatabase(
            sqliteURL: urls.sqlite,
            walURL: urls.wal,
            shmURL: urls.shm
        )
        let watchEndurance = try #require(result.watchEnduranceRecords.first)
        #expect(abs((watchEndurance.avgRectifierCurrentMA ?? 0) - 420.5) < 0.001)
        #expect(abs((watchEndurance.avgRectifierVoltageV ?? 0) - 5.12) < 0.001)
        #expect(abs((watchEndurance.estimatedRectifierPowerW ?? 0) - 2.15) < 0.001)
        #expect(watchEndurance.magneticChargingSampleCount == 360)
        #expect(watchEndurance.lowPowerSeconds == 600)
        #expect(watchEndurance.payloadJSON?.isEmpty == false)
        #expect(watchEndurance.cycleCount == 468)
    }

    @Test("T-09 未知列写入 extraAttributesJSON，空表数据可写入")
    func unknownColumnFallback() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-unknown-column")
        let urls = try Fixtures.makeLegacyDatabase(in: directory, includeUnknownColumn: true)
        let result = try LegacySQLiteImporter.importDatabase(
            sqliteURL: urls.sqlite,
            walURL: urls.wal,
            shmURL: urls.shm
        )
        let record = try #require(result.batteryRecords.first)
        let extras = try #require(record.extraAttributesJSON)
        #expect(extras.contains("future_metric"))
        #expect(result.chargePowerSessions.first?.sessionID == "session-1")
        #expect(result.chargePowerSessions.first?.samples.first?.rawW == 24.5)
    }

    @Test("T-10 缺失 -wal 时降级只读导入并给出告警")
    func missingWALFallback() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-no-wal")
        let urls = try Fixtures.makeLegacyDatabase(in: directory, useWAL: false)
        let result = try LegacySQLiteImporter.importDatabase(sqliteURL: urls.sqlite)
        #expect(result.integrityCheckPassed)
        #expect(result.walMissingFallback)
        #expect(result.warnings.contains("wal_missing_fallback"))
        #expect(result.batteryRecords.count == 5)
    }

    @Test("损坏数据库抛出 integrityCheckFailed")
    func corruptedDatabase() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-corrupt")
        let url = directory.appendingPathComponent("Broken.sqlite")
        try "not a database".write(to: url, atomically: true, encoding: .utf8)
        var caught = false
        do {
            _ = try LegacySQLiteImporter.importDatabase(sqliteURL: url)
        } catch {
            caught = true
        }
        #expect(caught)
    }

    @Test("源文件不被修改（哈希前后一致）")
    func sourceFileUntouched() throws {
        let directory = try Fixtures.makeTemporaryDirectory("legacy-untouched")
        let urls = try Fixtures.makeLegacyDatabase(in: directory)
        let before = try StreamingHasher.hashFile(at: urls.sqlite)
        _ = try LegacySQLiteImporter.importDatabase(sqliteURL: urls.sqlite, walURL: urls.wal, shmURL: urls.shm)
        let after = try StreamingHasher.hashFile(at: urls.sqlite)
        #expect(before == after)
    }
}
