import Foundation

public struct ShareInboxFileEntry: Codable, Sendable, Hashable {
    public var fileName: String
    public var sizeBytes: Int64

    public init(fileName: String, sizeBytes: Int64) {
        self.fileName = fileName
        self.sizeBytes = sizeBytes
    }
}

/// App Group 收件箱清单：Extension 只写此文件，不做任何解析。
public struct ShareInboxManifest: Codable, Sendable, Hashable {
    public var batchID: UUID
    public var createdAt: Date
    public var sourceApp: String
    public var files: [ShareInboxFileEntry]

    public init(batchID: UUID, createdAt: Date, sourceApp: String, files: [ShareInboxFileEntry]) {
        self.batchID = batchID
        self.createdAt = createdAt
        self.sourceApp = sourceApp
        self.files = files
    }

    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public func write(to directory: URL) throws {
        let url = directory.appendingPathComponent(AppGroupConstants.manifestFileName)
        let data = try Self.encoder().encode(self)
        try data.write(to: url, options: .atomic)
    }

    public static func read(from directory: URL) throws -> ShareInboxManifest {
        let url = directory.appendingPathComponent(AppGroupConstants.manifestFileName)
        let data = try Data(contentsOf: url)
        return try decoder().decode(ShareInboxManifest.self, from: data)
    }
}
