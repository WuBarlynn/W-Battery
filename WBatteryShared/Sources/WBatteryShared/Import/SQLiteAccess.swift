import Foundation
import SQLite3

/// SQLite 单元格值（只读查询用）。
public enum SQLiteValue: Sendable, Hashable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)

    public var intValue: Int? {
        switch self {
        case .integer(let value): return Int(value)
        case .real(let value): return Int(value.rounded())
        case .text(let value): return Int(value.trimmingCharacters(in: .whitespaces))
        case .blob, .null: return nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case .integer(let value): return Double(value)
        case .real(let value): return value
        case .text(let value): return Double(value.trimmingCharacters(in: .whitespaces))
        case .blob, .null: return nil
        }
    }

    public var stringValue: String? {
        switch self {
        case .text(let value): return value
        case .integer(let value): return String(value)
        case .real(let value): return String(value)
        case .blob(let data): return String(data: data, encoding: .utf8)
        case .null: return nil
        }
    }

    public var boolValue: Bool? {
        switch self {
        case .integer(let value): return value != 0
        case .real(let value): return value != 0
        case .text(let value):
            let lowered = value.lowercased()
            if ["1", "true", "yes"].contains(lowered) { return true }
            if ["0", "false", "no"].contains(lowered) { return false }
            return nil
        case .blob, .null: return nil
        }
    }

    public var isNull: Bool {
        if case .null = self { return true }
        return false
    }
}

/// 只读 SQLite 封装（系统 C 库，零第三方依赖）。
public final class SQLiteDatabase {
    private var handle: OpaquePointer?

    public init(path: String, flags: Int32) throws {
        var db: OpaquePointer?
        let result = sqlite3_open_v2(path, &db, flags, nil)
        guard result == SQLITE_OK, let db else {
            let message = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            if let db { sqlite3_close(db) }
            throw LegacyImportError.cannotOpenDatabase(message)
        }
        handle = db
    }

    deinit {
        if let handle {
            sqlite3_close(handle)
        }
    }

    public func execute(_ sql: String) throws {
        guard let handle else { throw LegacyImportError.cannotOpenDatabase("closed") }
        var errorMessage: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(handle, sql, nil, nil, &errorMessage)
        if result != SQLITE_OK {
            let message = errorMessage.map { String(cString: $0) } ?? "exec failed"
            sqlite3_free(errorMessage)
            throw LegacyImportError.migrationFailed(message)
        }
    }

    public func tableNames() throws -> [String] {
        try stringColumn(query: "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")
    }

    public func columnNames(of table: String) throws -> [String] {
        let rows = try dictionaryRows(query: "PRAGMA table_info(" + quoted(table) + ")")
        return rows.compactMap { $0["name"]?.stringValue }
    }

    public func rows(table: String) throws -> [[String: SQLiteValue]] {
        try dictionaryRows(query: "SELECT * FROM " + quoted(table))
    }

    public func singleString(_ sql: String) throws -> String? {
        try scalar(query: sql)?.stringValue
    }

    public func singleInt(_ sql: String) throws -> Int? {
        try scalar(query: sql)?.intValue
    }

    private func scalar(query sql: String) throws -> SQLiteValue? {
        guard let handle else { throw LegacyImportError.cannotOpenDatabase("closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw LegacyImportError.migrationFailed(String(cString: sqlite3_errmsg(handle)))
        }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return value(from: statement, column: 0)
    }

    private func stringColumn(query sql: String) throws -> [String] {
        guard let handle else { throw LegacyImportError.cannotOpenDatabase("closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw LegacyImportError.migrationFailed(String(cString: sqlite3_errmsg(handle)))
        }
        defer { sqlite3_finalize(statement) }
        var values: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let text = sqlite3_column_text(statement, 0) {
                values.append(String(cString: text))
            }
        }
        return values
    }

    private func dictionaryRows(query sql: String) throws -> [[String: SQLiteValue]] {
        guard let handle else { throw LegacyImportError.cannotOpenDatabase("closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw LegacyImportError.migrationFailed(String(cString: sqlite3_errmsg(handle)))
        }
        defer { sqlite3_finalize(statement) }

        let columnCount = sqlite3_column_count(statement)
        var names: [String] = []
        names.reserveCapacity(Int(columnCount))
        for index in 0..<columnCount {
            names.append(String(cString: sqlite3_column_name(statement, index)))
        }

        var rows: [[String: SQLiteValue]] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            var row: [String: SQLiteValue] = [:]
            for index in 0..<columnCount {
                row[names[Int(index)]] = value(from: statement, column: index)
            }
            rows.append(row)
        }
        return rows
    }

    private func value(from statement: OpaquePointer, column: Int32) -> SQLiteValue {
        switch sqlite3_column_type(statement, column) {
        case SQLITE_INTEGER:
            return .integer(sqlite3_column_int64(statement, column))
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(statement, column))
        case SQLITE_TEXT:
            if let text = sqlite3_column_text(statement, column) {
                return .text(String(cString: text))
            }
            return .null
        case SQLITE_BLOB:
            let length = sqlite3_column_bytes(statement, column)
            if let bytes = sqlite3_column_blob(statement, column), length > 0 {
                return .blob(Data(bytes: bytes, count: Int(length)))
            }
            return .blob(Data())
        default:
            return .null
        }
    }

    private func quoted(_ identifier: String) -> String {
        let escaped = identifier.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"" + escaped + "\""
    }
}
