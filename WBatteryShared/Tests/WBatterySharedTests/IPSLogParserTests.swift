import Foundation
import Testing
@testable import WBatteryShared

@Suite("T-06 / T-08 .ips 解析与设备识别")
struct IPSLogParserTests {
    @Test("日报解析：取最新 UpdateTime 的电池事件")
    func analyticsParsing() throws {
        let directory = try Fixtures.makeTemporaryDirectory("ips-analytics")
        let url = try Fixtures.makeAnalyticsIPS(in: directory)
        let hashes = try StreamingHasher.hashFile(at: url)
        let summary = try IPSLogParser.parse(fileURL: url, hashes: hashes)

        #expect(summary.hasBatteryData)
        #expect(summary.deviceKind == .iphone)
        #expect(summary.fileKind == .ipsAnalytics)
        #expect(summary.batteryRecord?.nominalChargeCapacity == 3736)
        #expect(summary.batteryRecord?.cycleCount == 189)
        #expect(summary.batteryRecord?.minimumFCC == 1514)
        #expect(summary.batteryRecord?.maximumFCC == 3793)
        #expect(abs((summary.batteryRecord?.minimumTemperatureC ?? 0) - 5.1) < 0.001)
        #expect(abs((summary.batteryRecord?.maximumTemperatureC ?? 0) - 50.1) < 0.001)
        #expect(summary.batteryRecord?.maximumDischargeCurrentMA == 6661)
        #expect(summary.batteryRecord?.fileMD5 == hashes.md5)
        #expect(summary.batteryRecord?.legacySHA256 == hashes.sha256)
        #expect(abs(summary.analysisDate.timeIntervalSince1970 - 1_798_560_000) < 1)
        #expect(summary.systemVersion == "iPhone OS 27.2.1 (24B156)")
        #expect(summary.enduranceRecord?.unpluggedTotalDurationSeconds == 61200)
        #expect(summary.enduranceRecord?.unpluggedCount == 3)
        #expect(summary.supplementaryEventsJSON["BatteryTimeAtHighSocLast"] != nil)
    }

    @Test("会话文件识别为无电池数据")
    func sessionFileSkipped() throws {
        let directory = try Fixtures.makeTemporaryDirectory("ips-session")
        let url = try Fixtures.makeSessionIPS(in: directory)
        let summary = try IPSLogParser.parse(fileURL: url)
        #expect(summary.fileKind == .ipsSession)
        #expect(!summary.hasBatteryData)
        #expect(summary.warnings.contains("no_battery_events"))
    }

    @Test("T-08 Watch 识别不依赖 hardware_identifier")
    func watchDeviceIdentification() {
        let kind = IPSLogParser.resolveDeviceKind(
            osVersion: "Watch OS 26.6 (23U67)",
            fileName: "Analytics-2026-12-23-000754.0003.ips.ca.synced",
            ncc: 275
        )
        #expect(kind == .watch)

        let filenameFallback = IPSLogParser.resolveDeviceKind(
            osVersion: nil,
            fileName: "Analytics-2026-12-23-000754.0003.ips.ca.synced",
            ncc: 3000
        )
        #expect(filenameFallback == .watch)

        let nccFallback = IPSLogParser.resolveDeviceKind(osVersion: nil, fileName: "Analytics-x.ips", ncc: 275)
        #expect(nccFallback == .watch)

        let phone = IPSLogParser.resolveDeviceKind(
            osVersion: "iPhone OS 27.2.1 (24B156)",
            fileName: "Analytics-2026-12-30-080012.ips.ca.synced",
            ncc: 3736
        )
        #expect(phone == .iphone)
    }

    @Test("文件类型判定覆盖 SQLite 与伴随文件")
    func fileClassification() {
        #expect(IPSLogParser.classify(fileName: "BatteryData.sqlite") == .sqlite)
        #expect(IPSLogParser.classify(fileName: "BatteryData.sqlite-wal") == .sqliteWal)
        #expect(IPSLogParser.classify(fileName: "BatteryData.sqlite-shm") == .sqliteShm)
        #expect(IPSLogParser.classify(fileName: "Analytics-2026-12-30-080012.ips.ca.synced") == .ipsAnalytics)
        #expect(IPSLogParser.classify(fileName: "Analytics-2026-12-30-000754-session.ips.ca.synced") == .ipsSession)
    }
}
