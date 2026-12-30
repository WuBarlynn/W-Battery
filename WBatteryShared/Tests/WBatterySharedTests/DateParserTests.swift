import Foundation
import Testing
@testable import WBatteryShared

@Suite("T-02 多格式时间纪元转换")
struct DateParserTests {
    @Test("Unix 秒文本解析为 2026-12-30 00:00 UTC+8")
    func unixSecondsText() throws {
        let date = try #require(FlexibleDateParser.date(fromLegacyText: "1798560000.0"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        #expect(components.year == 2026)
        #expect(components.month == 12)
        #expect(components.day == 30)
        #expect(components.hour == 0)
        #expect(components.minute == 0)
        #expect(components.second == 0)
        #expect(abs(date.timeIntervalSince1970 - 1_798_560_000) < 0.5)
    }

    @Test("ISO-8601 UTC 字符串在 UTC+8 展示为 08:42:35")
    func iso8601String() throws {
        let date = try #require(FlexibleDateParser.date(fromLegacyText: "2026-12-30T00:42:35Z"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Fixtures.utc8
        let components = calendar.dateComponents([.hour, .minute, .second], from: date)
        #expect(components.hour == 8)
        #expect(components.minute == 42)
        #expect(components.second == 35)
    }

    @Test("带毫秒的 ISO-8601 也能解析")
    func iso8601WithMilliseconds() throws {
        let date = try #require(FlexibleDateParser.date(fromLegacyText: "2026-12-30T00:42:35.106Z"))
        #expect(abs(date.timeIntervalSince1970 - 1_798_591_355.106) < 0.01)
    }

    @Test("小于阈值的时间按 2001 纪元解释")
    func appleEpochFallback() throws {
        // 800_000_000 秒（自 2001-01-01）≈ 2026-05-19
        let date = try #require(FlexibleDateParser.date(fromLegacyNumber: 800_000_000))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let year = calendar.component(.year, from: date)
        #expect(year >= 2026)
        #expect(abs(date.timeIntervalSinceReferenceDate - 800_000_000) < 0.5)
    }

    @Test("文件名日期抽取为本地午夜")
    func fileNameDate() throws {
        let date = try #require(
            FlexibleDateParser.analysisDate(
                fromFileName: "Analytics-2026-12-30-080012.ips.ca.synced",
                timeZone: Fixtures.utc8
            )
        )
        #expect(abs(date.timeIntervalSince1970 - 1_798_560_000) < 0.5)
    }

    @Test("Header timestamp 解析带时区偏移")
    func headerTimestamp() throws {
        let parsed = try #require(
            FlexibleDateParser.date(fromIPSHeaderTimestamp: "2026-12-30 08:00:12.00 +0800")
        )
        // 2026-12-30 00:00:12 UTC
        #expect(abs(parsed.date.timeIntervalSince1970 - (1_798_588_812)) < 1.5)
        #expect(parsed.timeZone.secondsFromGMT() == 8 * 3600)
    }
}
