import Foundation

/// 既有导入指纹索引：同时覆盖 MD5、SHA-256（旧库 file_md5 实为 SHA-256）与文件名。
public struct ImportFingerprintIndex: Sendable {
    public var md5Hashes: Set<String> = []
    public var sha256Hashes: Set<String> = []
    public var fileNames: Set<String> = []

    public init(md5Hashes: Set<String> = [], sha256Hashes: Set<String> = [], fileNames: Set<String> = []) {
        self.md5Hashes = md5Hashes
        self.sha256Hashes = sha256Hashes
        self.fileNames = fileNames
    }

    public func contains(md5: String?, sha256: String?, fileName: String?) -> Bool {
        if let md5, md5Hashes.contains(md5) { return true }
        if let sha256, sha256Hashes.contains(sha256) { return true }
        if let fileName, fileNames.contains(fileName) { return true }
        return false
    }
}

public enum DuplicateDecision: Sendable, Hashable {
    case new
    case duplicate
    /// 同名但内容哈希不同：默认跳过，允许用户在预览页选择覆盖。
    case sameNameUpdated
}

public enum DuplicateDetector {
    public static func evaluate(
        hashes: FileHashes,
        fileName: String,
        index: ImportFingerprintIndex
    ) -> DuplicateDecision {
        if index.md5Hashes.contains(hashes.md5) || index.sha256Hashes.contains(hashes.sha256) {
            return .duplicate
        }
        if index.fileNames.contains(fileName) {
            return .sameNameUpdated
        }
        return .new
    }
}
