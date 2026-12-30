import Foundation

enum PulseFormat {
    static func number(_ value: Double?, digits: Int = 0) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.\(digits)f", value)
    }

    static func int(_ value: Int?) -> String {
        guard let value else { return "—" }
        return "\(value)"
    }

    static func percent(_ value: Double?, digits: Int = 1) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.\(digits)f%%", value)
    }

    static func signed(_ value: Double?, digits: Int = 2, suffix: String = "") -> String {
        guard let value, value.isFinite else { return "—" }
        let sign = value > 0 ? "+" : ""
        return sign + String(format: "%.\(digits)f", value) + suffix
    }

    static func hours(fromSeconds seconds: Double?) -> String {
        guard let seconds, seconds.isFinite else { return "—" }
        let hours = seconds / 3600
        return String(format: "%.1f 小时", hours)
    }

    static func hours(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.2f h", value)
    }

    static func duration(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite else { return "—" }
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 { return "\(hours) 小时 \(minutes) 分" }
        return "\(minutes) 分"
    }

    static func date(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits))
    }

    static func monthDay(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(.dateTime.month(.twoDigits).day(.twoDigits))
    }

    static func dateTime(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits).hour().minute())
    }

    static func temperature(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f °C", value)
    }

    static func capacity(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.0f mAh", value)
    }

    static func watt(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.2f W", value)
    }

    static func bytes(_ value: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: value)
    }

    static func relativeDays(_ days: Int?) -> String {
        guard let days else { return "—" }
        if days <= 0 { return "今天" }
        return "\(days) 天前"
    }
}
