import Foundation
import Testing
@testable import WBatteryShared

@Suite("T-04 / T-05 稳定性与数据中断算法")
struct AnalyticsTests {
    @Test("T-04 低温触发 FCC 极值刷新被准确标记")
    func thermalAnomalies() {
        let series = Fixtures.dailyStabilitySeries()
        let anomalies = StabilityAnalyzer.detectThermalFCCAnomalies(in: series)
        let dates = anomalies.map { $0.date }
        #expect(dates.contains(Fixtures.date(2026, 12, 15)))
        #expect(dates.contains(Fixtures.date(2026, 12, 26)))
        #expect(anomalies.count == 2)

        let first = anomalies.first { $0.date == Fixtures.date(2026, 12, 15) }
        #expect(first?.minimumFCC == 3059)
        #expect(first?.previousMinimumFCC == 3404)
        #expect(first?.delta == -345)

        let second = anomalies.first { $0.date == Fixtures.date(2026, 12, 26) }
        #expect(second?.minimumFCC == 1514)
        #expect(second?.delta == -1545)
    }

    @Test("T-04 继承传播与真实稳定分为 S 级")
    func stabilityReport() {
        let series = Fixtures.dailyStabilitySeries()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        let reference = Fixtures.date(2026, 12, 30)
        let report = StabilityAnalyzer.analyze(points: series, referenceDate: reference, calendar: calendar)

        #expect(report.anomalyDates.contains(Fixtures.date(2026, 12, 15)))
        #expect(report.anomalyDates.contains(Fixtures.date(2026, 12, 26)))
        #expect(report.inheritedAnomalySources[Fixtures.date(2026, 12, 24)] == Fixtures.date(2026, 12, 15))
        #expect(report.inheritedAnomalySources[Fixtures.date(2026, 12, 30)] == Fixtures.date(2026, 12, 26))
        #expect(report.thermalLockedIn)
        #expect(report.historicalAmplitude == 2279)
        #expect((report.latestScore ?? 0) >= 95.0)
        #expect(report.latestRank == "S")
    }

    @Test("稳定分等级阈值边界")
    func rankThresholds() {
        #expect(CellStabilityRank.rank(for: 97.8) == "S")
        #expect(CellStabilityRank.rank(for: 92) == "S")
        #expect(CellStabilityRank.rank(for: 91.9) == "A")
        #expect(CellStabilityRank.rank(for: 82) == "A")
        #expect(CellStabilityRank.rank(for: 75) == "B")
        #expect(CellStabilityRank.rank(for: 60) == "C")
        #expect(CellStabilityRank.rank(for: 40) == "D")
    }

    @Test("T-05 Watch 落后 7 天触发 critical")
    func dataGapDetection() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        let iphoneDates = [Fixtures.date(2026, 12, 28), Fixtures.date(2026, 12, 29), Fixtures.date(2026, 12, 30)]
        let watchDates = [
            Fixtures.date(2026, 12, 20), Fixtures.date(2026, 12, 21),
            Fixtures.date(2026, 12, 22), Fixtures.date(2026, 12, 23)
        ]
        let report = DataGapDetector.evaluate(
            iphoneDates: iphoneDates,
            watchDates: watchDates,
            referenceDate: Fixtures.date(2026, 12, 30),
            calendar: calendar
        )
        let watch = try! #require(report.status(for: .watch))
        #expect(watch.daysSinceLast == 7)
        #expect(watch.severity == .critical)
        #expect(watch.lastRecordDate == Fixtures.date(2026, 12, 23))
        #expect(report.pairedLagDays == 7)
        #expect(report.pairedLagDescription?.contains("7") == true)
    }

    @Test("序列内部缺口识别")
    func sequenceGaps() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        let dates = [
            Fixtures.date(2026, 12, 20),
            Fixtures.date(2026, 12, 24),
            Fixtures.date(2026, 12, 25)
        ]
        let report = DataGapDetector.evaluate(
            iphoneDates: dates,
            watchDates: [],
            referenceDate: Fixtures.date(2026, 12, 25),
            calendar: calendar
        )
        #expect(report.sequenceGaps.contains { $0.days == 4 })
    }

    @Test("衰减预测：明显衰减时输出寿命预测")
    func degradationPrediction() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        var points: [StabilityPoint] = []
        for offset in 0..<60 {
            let health = 100.0 - Double(offset) * 0.1
            points.append(
                StabilityPoint(
                    date: calendar.date(byAdding: .day, value: offset, to: Fixtures.date(2026, 10, 1))!,
                    nominalChargeCapacity: health * 36.92,
                    appleRawMaxCapacity: health * 37.0,
                    minimumTemperatureC: 20,
                    healthPercentage: health,
                    cycleCount: offset * 2
                )
            )
        }
        let report = DegradationPredictor.predict(
            points: points,
            referenceDate: Fixtures.date(2026, 11, 29),
            calendar: calendar
        )
        #expect(!report.isPlateau)
        #expect((report.slopePerCycle ?? 0) < 0)
        #expect((report.remainingCycles ?? 0) > 0)
        #expect(report.predictedDate != nil)
        #expect(report.monthlyLossPercent != nil)
    }

    @Test("衰减预测：平台期不输出虚假报废日期")
    func degradationPlateau() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        var points: [StabilityPoint] = []
        for offset in 0..<60 {
            points.append(
                StabilityPoint(
                    date: calendar.date(byAdding: .day, value: offset, to: Fixtures.date(2026, 10, 1))!,
                    nominalChargeCapacity: 3736,
                    appleRawMaxCapacity: 3782,
                    healthPercentage: 101.2,
                    cycleCount: offset * 2
                )
            )
        }
        let report = DegradationPredictor.predict(
            points: points,
            referenceDate: Fixtures.date(2026, 11, 29),
            calendar: calendar
        )
        #expect(report.isPlateau)
        #expect(report.predictedDate == nil)
        #expect(report.message.contains("平台"))
    }

    @Test("T-07 跨源去重：SHA-256 命中旧库 file_md5")
    func duplicateDetection() throws {
        let directory = try Fixtures.makeTemporaryDirectory("dedupe")
        let ipsURL = try Fixtures.makeAnalyticsIPS(in: directory)
        let ipsHashes = try StreamingHasher.hashFile(at: ipsURL)

        let index = ImportFingerprintIndex(
            md5Hashes: ["00000000000000000000000000000000"],
            sha256Hashes: [ipsHashes.sha256],
            fileNames: []
        )
        #expect(DuplicateDetector.evaluate(hashes: ipsHashes, fileName: ipsURL.lastPathComponent, index: index) == .duplicate)

        let emptyIndex = ImportFingerprintIndex()
        #expect(DuplicateDetector.evaluate(hashes: ipsHashes, fileName: ipsURL.lastPathComponent, index: emptyIndex) == .new)

        let sameNameIndex = ImportFingerprintIndex(fileNames: [ipsURL.lastPathComponent])
        #expect(
            DuplicateDetector.evaluate(hashes: ipsHashes, fileName: ipsURL.lastPathComponent, index: sameNameIndex)
                == .sameNameUpdated
        )
    }

    @Test("哈希流式计算与内存计算一致")
    func hashingConsistency() throws {
        let directory = try Fixtures.makeTemporaryDirectory("hash")
        let url = directory.appendingPathComponent("sample.bin")
        let data = Data((0..<300_000).map { UInt8($0 % 251) })
        try data.write(to: url)
        let fileHashes = try StreamingHasher.hashFile(at: url)
        let memoryHashes = StreamingHasher.hashData(data)
        #expect(fileHashes == memoryHashes)
        #expect(fileHashes.md5.count == 32)
        #expect(fileHashes.sha256.count == 64)
    }
}
