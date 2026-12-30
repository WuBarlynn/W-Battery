import Foundation
import Testing
@testable import WBatteryShared

@Suite("文件格式嗅探")
struct FileSnifferTests {
    @Test("无扩展名的 SQLite 文件可被识别")
    func sqliteMagic() throws {
        let directory = try Fixtures.makeTemporaryDirectory("sniff-sqlite")
        let url = directory.appendingPathComponent("database.dat")
        var data = Data("SQLite format 3\u{0}".utf8)
        data.append(Data(repeating: 0, count: 128))
        try data.write(to: url)
        #expect(FileFormatSniffer.kind(at: url, fallbackFileName: "database.dat") == .sqlite)
    }

    @Test("被改名的 .ips 日志可被识别")
    func analyticsContent() throws {
        let directory = try Fixtures.makeTemporaryDirectory("sniff-ips")
        let url = directory.appendingPathComponent("log.txt")
        let content = "{\"bug_type\":\"211\",\"os_version\":\"iPhone OS 27.2.1\"}\n"
        try content.write(to: url, atomically: true, encoding: .utf8)
        #expect(FileFormatSniffer.kind(at: url, fallbackFileName: "log.txt") == .ipsAnalytics)
    }

    @Test("未知内容保持 unknown")
    func unknown() throws {
        let directory = try Fixtures.makeTemporaryDirectory("sniff-unknown")
        let url = directory.appendingPathComponent("notes.dat")
        try "hello world".write(to: url, atomically: true, encoding: .utf8)
        #expect(FileFormatSniffer.kind(at: url, fallbackFileName: "notes.dat") == .unknown)
    }
}
