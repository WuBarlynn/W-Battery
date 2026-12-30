import Foundation

/// 旧库存在三种时间写法，必须统一无损解析：
/// 1. battery_data.analysis_date / watch_battery_data.analysis_date：Unix 秒浮点数的 TEXT（如 "1798560000.0"）
/// 2. endurance_analysis / bt_xuhang / watch_endurance_analysis / hang_data_file：ISO-8601 UTC（部分带毫秒）
/// 3. battery_manual_reset_state：REAL Unix 秒，极小值兼容按 2001 纪元换算
public enum FlexibleDateParser {
    /// 2026 年附近的 Unix 秒下界，用于区分 Unix 秒与 2001 纪元秒。
    private static let unixSecondsThreshold: Double = 1_200_000_000

    public static func unixSeconds(_ value: Double) -> Date? {
        guard value.isFinite, value > 0 else { return nil }
        if value >= unixSecondsThreshold {
            return Date(timeIntervalSince1970: value)
        }
        // 兼容 2001-01-01 纪元（Core Data 默认时间基准）
        return Date(timeIntervalSinceReferenceDate: value)
    }

    /// 处理 REAL / INTEGER 时间列：大于阈值视为 Unix 秒，否则按 2001 纪元解释。
    public static func date(fromLegacyNumber value: Double?) -> Date? {
        guard let value else { return nil }
        return unixSeconds(value)
    }

    /// 处理旧库 TEXT 时间列，自动识别 Unix 秒字符串 / ISO-8601 / "yyyy-MM-dd HH:mm:ss" 格式。
    public static func date(fromLegacyText raw: String?) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "null" else { return nil }
        if let numeric = Double(trimmed) {
            return unixSeconds(numeric)
        }
        return date(fromISO8601: trimmed) ?? date(fromDisplayFormat: trimmed)
    }

    public static func date(fromISO8601 raw: String?) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: trimmed) { return date }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: trimmed) { return date }

        let dateOnly = DateFormatter()
        dateOnly.locale = Locale(identifier: "en_US_POSIX")
        dateOnly.timeZone = TimeZone(secondsFromGMT: 0)
        dateOnly.dateFormat = "yyyy-MM-dd"
        return dateOnly.date(from: trimmed)
    }

    /// 解析 .ips Header 中的 timestamp，如 "2026-12-30 08:00:12.00 +0800"。
    public static func date(fromIPSHeaderTimestamp raw: String?) -> (date: Date, timeZone: TimeZone)? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let iso = date(fromISO8601: trimmed) {
            return (iso, TimeZone.current)
        }

        let formats = ["yyyy-MM-dd HH:mm:ss.SS Z", "yyyy-MM-dd HH:mm:ss Z", "yyyy-MM-dd HH:mm:ss.SSS Z"]
        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) {
                let zone = formatter.timeZone ?? TimeZone.current
                return (date, zone)
            }
        }
        return nil
    }

    public static func date(fromDisplayFormat raw: String) -> Date? {
        let formats = [
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd HH:mm:ss.SSS",
            "yyyy/MM/dd HH:mm:ss",
            "yyyy-MM-dd"
        ]
        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) { return date }
        }
        return nil
    }

    /// 从 Analytics-2026-12-30-080012.ips.ca.synced 抽取本地日期午夜。
    public static func analysisDate(fromFileName fileName: String, timeZone: TimeZone) -> Date? {
        guard let components = dateComponents(fromFileName: fileName) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: components)
    }

    public static func dateComponents(fromFileName fileName: String) -> DateComponents? {
        let pattern = #"(\d{4})-(\d{2})-(\d{2})"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(fileName.startIndex..<fileName.endIndex, in: fileName)
        guard let match = regex.firstMatch(in: fileName, range: range), match.numberOfRanges == 4 else {
            return nil
        }
        var values: [Int] = []
        for index in 1...3 {
            guard let sub = Range(match.range(at: index), in: fileName),
                  let value = Int(fileName[sub]) else { return nil }
            values.append(value)
        }
        return DateComponents(year: values[0], month: values[1], day: values[2], hour: 0, minute: 0, second: 0)
    }
}
