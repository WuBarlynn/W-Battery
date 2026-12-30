import Foundation

public enum DeviceKind: String, Codable, CaseIterable, Sendable, Hashable {
    case iphone
    case watch
    case unknown

    public var displayName: String {
        switch self {
        case .iphone: return "iPhone"
        case .watch: return "Apple Watch"
        case .unknown: return "未知设备"
        }
    }

    public var compactDisplayName: String {
        switch self {
        case .iphone: return "手机"
        case .watch: return "手表"
        case .unknown: return "未知"
        }
    }

    public var symbolName: String {
        switch self {
        case .iphone: return "iphone"
        case .watch: return "applewatch"
        case .unknown: return "questionmark.circle"
        }
    }
}

public enum ImportSourceKind: String, Codable, Sendable, Hashable {
    case legacySQLite
    case nativeIPS
    case manualBaseline
}

public enum ImportEntryPoint: String, Codable, Sendable, Hashable {
    case filePicker
    case shareExtension
    case openURL

    public var displayName: String {
        switch self {
        case .filePicker: return "文件选择器"
        case .shareExtension: return "系统分享"
        case .openURL: return "外部打开"
        }
    }
}

public enum ImportedFileStatus: String, Codable, Sendable, Hashable {
    case pending
    case parsedReady
    case imported
    case skippedDuplicate
    case skippedNoBatteryData
    case failed

    public var displayName: String {
        switch self {
        case .pending: return "待处理"
        case .parsedReady: return "待确认"
        case .imported: return "已导入"
        case .skippedDuplicate: return "跳过重复"
        case .skippedNoBatteryData: return "无电池数据"
        case .failed: return "失败"
        }
    }
}

public enum ImportedFileKind: String, Codable, Sendable, Hashable {
    case sqlite
    case sqliteWal
    case sqliteShm
    case ipsAnalytics
    case ipsSession
    case unknown

    public var displayName: String {
        switch self {
        case .sqlite: return "SQLite 数据库"
        case .sqliteWal: return "SQLite WAL"
        case .sqliteShm: return "SQLite SHM"
        case .ipsAnalytics: return "分析日志"
        case .ipsSession: return "会话日志"
        case .unknown: return "未知文件"
        }
    }

    public var isCompanion: Bool {
        self == .sqliteWal || self == .sqliteShm
    }
}

public enum GapSeverity: String, Codable, Sendable, Hashable, Comparable {
    case ok
    case warning
    case critical

    public var displayName: String {
        switch self {
        case .ok: return "正常"
        case .warning: return "需留意"
        case .critical: return "需处理"
        }
    }

    private var rank: Int {
        switch self {
        case .ok: return 0
        case .warning: return 1
        case .critical: return 2
        }
    }

    public static func < (lhs: GapSeverity, rhs: GapSeverity) -> Bool {
        lhs.rank < rhs.rank
    }
}
