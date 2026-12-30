import Foundation

/// 通过文件头识别真实格式，避免文件被重命名或没有扩展名时被判为不支持。
public enum FileFormatSniffer {
    public static func kind(at url: URL, fallbackFileName: String) -> ImportedFileKind {
        let byName = IPSLogParser.classify(fileName: fallbackFileName)
        if byName != .unknown {
            return byName
        }

        guard let handle = try? FileHandle(forReadingFrom: url) else { return .unknown }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: 256)) ?? Data()
        guard !head.isEmpty else { return .unknown }

        let sqliteMagic = Data("SQLite format 3\u{0}".utf8)
        if head.starts(with: sqliteMagic) || head.starts(with: Data("SQLite format 3".utf8)) {
            return .sqlite
        }

        if let text = String(data: head, encoding: .utf8), text.contains("bug_type") {
            return .ipsAnalytics
        }
        return .unknown
    }
}
