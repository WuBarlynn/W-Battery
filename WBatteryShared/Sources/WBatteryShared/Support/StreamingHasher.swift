import CryptoKit
import Foundation

public struct FileHashes: Sendable, Hashable {
    public let md5: String
    public let sha256: String
    public let sizeBytes: Int64

    public init(md5: String, sha256: String, sizeBytes: Int64) {
        self.md5 = md5
        self.sha256 = sha256
        self.sizeBytes = sizeBytes
    }
}

/// 流式双哈希：MD5（32 位小写 hex，主去重键）与 SHA-256（64 位小写 hex，兼容旧库 file_md5）。
/// 全程分块读取，峰值内存与文件体积无关。
public enum StreamingHasher {
    private static let chunkSize = 262_144

    public static func hashFile(at url: URL) throws -> FileHashes {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var md5 = Insecure.MD5()
        var sha256 = SHA256()
        var size: Int64 = 0

        while let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty {
            md5.update(data: chunk)
            sha256.update(data: chunk)
            size += Int64(chunk.count)
        }

        return FileHashes(
            md5: hexString(md5.finalize()),
            sha256: hexString(sha256.finalize()),
            sizeBytes: size
        )
    }

    public static func hashData(_ data: Data) -> FileHashes {
        var md5 = Insecure.MD5()
        var sha256 = SHA256()
        md5.update(data: data)
        sha256.update(data: data)
        return FileHashes(
            md5: hexString(md5.finalize()),
            sha256: hexString(sha256.finalize()),
            sizeBytes: Int64(data.count)
        )
    }

    private static func hexString<D: Sequence>(_ digest: D) -> String where D.Element == UInt8 {
        var output = ""
        output.reserveCapacity(64)
        for byte in digest {
            output += String(format: "%02x", byte)
        }
        return output
    }
}
