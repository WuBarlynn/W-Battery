import Foundation
import SwiftData
import WBatteryShared

@Model
final class ImportBatch {
    @Attribute(.unique) var batchID: UUID = UUID()
    var createdAt: Date = Date()
    var completedAt: Date?
    var entryPointRaw: String = ImportEntryPoint.filePicker.rawValue
    var totalFiles: Int = 0
    var importedCount: Int = 0
    var skippedDuplicateCount: Int = 0
    var skippedNoDataCount: Int = 0
    var failedCount: Int = 0
    var summaryNote: String?

    @Relationship(deleteRule: .cascade, inverse: \ImportedFile.batch)
    var files: [ImportedFile] = []

    init(batchID: UUID = UUID(), entryPoint: ImportEntryPoint, createdAt: Date = Date()) {
        self.batchID = batchID
        self.entryPointRaw = entryPoint.rawValue
        self.createdAt = createdAt
    }

    var entryPoint: ImportEntryPoint {
        get { ImportEntryPoint(rawValue: entryPointRaw) ?? .filePicker }
        set { entryPointRaw = newValue.rawValue }
    }

    var sortedFiles: [ImportedFile] {
        files.sorted { $0.fileName < $1.fileName }
    }
}

@Model
final class ImportedFile {
    #Index<ImportedFile>([\.md5Hash], [\.sha256Hash], [\.fileName])

    var fileID: UUID = UUID()
    var fileName: String = ""
    var fileSizeBytes: Int64 = 0
    var md5Hash: String = ""
    var sha256Hash: String = ""
    var fileKindRaw: String = ImportedFileKind.unknown.rawValue
    var deviceKindRaw: String = DeviceKind.unknown.rawValue
    var statusRaw: String = ImportedFileStatus.pending.rawValue
    var errorMessage: String?
    var parsedRecordCount: Int = 0
    var importedAt: Date = Date()

    var batch: ImportBatch?

    init(
        fileName: String,
        fileSizeBytes: Int64,
        md5Hash: String,
        sha256Hash: String,
        fileKind: ImportedFileKind,
        deviceKind: DeviceKind,
        status: ImportedFileStatus,
        errorMessage: String? = nil,
        parsedRecordCount: Int = 0
    ) {
        self.fileName = fileName
        self.fileSizeBytes = fileSizeBytes
        self.md5Hash = md5Hash
        self.sha256Hash = sha256Hash
        self.fileKindRaw = fileKind.rawValue
        self.deviceKindRaw = deviceKind.rawValue
        self.statusRaw = status.rawValue
        self.errorMessage = errorMessage
        self.parsedRecordCount = parsedRecordCount
    }

    var fileKind: ImportedFileKind {
        get { ImportedFileKind(rawValue: fileKindRaw) ?? .unknown }
        set { fileKindRaw = newValue.rawValue }
    }

    var deviceKind: DeviceKind {
        get { DeviceKind(rawValue: deviceKindRaw) ?? .unknown }
        set { deviceKindRaw = newValue.rawValue }
    }

    var status: ImportedFileStatus {
        get { ImportedFileStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }
}
