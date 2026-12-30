import Foundation
import Observation
import SwiftData
import WBatteryShared

/// 两阶段批量导入引擎：批量预解析（不写库）→ 可确认预览 → 事务提交。
@MainActor
@Observable
final class BatchImportEngine {
    enum Stage: Equatable {
        case idle
        case parsing
        case ready
        case committing
        case finished
    }

    struct Payload: Sendable {
        var batteryRecords: [BatteryRecordDTO] = []
        var phoneEndurance: [PhoneEnduranceDTO] = []
        var screenOn: [ScreenOnEnduranceDTO] = []
        var watchEndurance: [WatchEnduranceDTO] = []
        var hangFiles: [HangTraceFileDTO] = []
        var hangEvents: [HangTraceEventDTO] = []
        var healthSnapshots: [HealthHistoryDTO] = []
        var chargeSessions: [ChargePowerSessionDTO] = []
        var chargeHistories: [ChargePowerHistoryDTO] = []
        var manualReset: ManualResetBaselineDTO?
        var fileColors: [FileColorTagDTO] = []

        var totalRecords: Int {
            batteryRecords.count + phoneEndurance.count + screenOn.count + watchEndurance.count
                + hangFiles.count + hangEvents.count + healthSnapshots.count + chargeSessions.count
                + chargeHistories.count + (manualReset == nil ? 0 : 1) + fileColors.count
        }
    }

    struct PendingFile: Identifiable, Sendable {
        let id: UUID = UUID()
        var fileName: String
        var stagedURL: URL
        var kind: ImportedFileKind
        var companionNames: [String] = []
        var walURL: URL?
        var shmURL: URL?
        var deviceKind: DeviceKind = .unknown
        var hashes: FileHashes?
        var status: ImportedFileStatus = .pending
        var isSelected: Bool = true
        var errorMessage: String?
        var notice: String?
        var payload: Payload?

        var expectedRecordCount: Int { payload?.totalRecords ?? 0 }
    }

    private struct ParseOutcome: Sendable {
        var hashes: FileHashes?
        var payload: Payload?
        var status: ImportedFileStatus
        var deviceKind: DeviceKind
        var errorMessage: String?
        var notice: String?
    }

    private(set) var stage: Stage = .idle
    private(set) var pendingFiles: [PendingFile] = []
    private(set) var progressText: String = ""
    private(set) var progressValue: Double = 0
    private(set) var lastBatchID: UUID?
    var entryPoint: ImportEntryPoint = .filePicker
    var errorMessage: String?
    /// 允许覆盖已导入的同名记录（哈希不同或用户主动重导）。
    private(set) var overwriteDuplicates: Bool = false
    /// 全部文件与既有导入重复时自动开启覆盖，避免确认按钮永久不可用。
    private(set) var autoOverwriteApplied: Bool = false

    private var stagingDirectory: URL?

    var selectedFiles: [PendingFile] {
        pendingFiles.filter { $0.isSelected && $0.status == .parsedReady }
    }

    var selectedRecordCount: Int {
        selectedFiles.reduce(0) { $0 + $1.expectedRecordCount }
    }

    var importedFileCount: Int { pendingFiles.filter { $0.status == .parsedReady }.count }
    var duplicateFileCount: Int { pendingFiles.filter { $0.status == .skippedDuplicate }.count }
    var noDataFileCount: Int { pendingFiles.filter { $0.status == .skippedNoBatteryData }.count }
    var failedFileCount: Int { pendingFiles.filter { $0.status == .failed }.count }
    var iphoneRecordCount: Int {
        pendingFiles.filter { $0.isSelected }.reduce(0) { partial, file in
            partial + (file.payload?.batteryRecords.filter { $0.deviceKind == .iphone }.count ?? 0)
        }
    }
    var watchRecordCount: Int {
        pendingFiles.filter { $0.isSelected }.reduce(0) { partial, file in
            partial + (file.payload?.batteryRecords.filter { $0.deviceKind == .watch }.count ?? 0)
        }
    }

    func reset() {
        if let stagingDirectory {
            try? FileManager.default.removeItem(at: stagingDirectory)
        }
        stagingDirectory = nil
        pendingFiles = []
        overwriteDuplicates = false
        autoOverwriteApplied = false
        stage = .idle
        progressText = ""
        progressValue = 0
        errorMessage = nil
        lastBatchID = nil
    }

    func setOverwriteDuplicates(_ enabled: Bool) {
        overwriteDuplicates = enabled
        for index in pendingFiles.indices {
            guard pendingFiles[index].status == .skippedDuplicate else { continue }
            if enabled {
                pendingFiles[index].status = .parsedReady
                pendingFiles[index].isSelected = true
                pendingFiles[index].notice = "已开启覆盖：确认后按设备 + 文件名覆盖旧记录"
            } else {
                pendingFiles[index].isSelected = false
                pendingFiles[index].status = .skippedDuplicate
                pendingFiles[index].notice = "内容哈希与既有导入重复，已自动跳过"
            }
        }
    }

    var selectableFileCount: Int {
        pendingFiles.filter { $0.status == .parsedReady }.count
    }

    /// 可分享/复制的导入诊断文本，便于定位设备侧问题。
    var diagnosticReport: String {
        var lines: [String] = [
            "W Battery 导入诊断",
            "阶段: \(stage)",
            "入口: \(entryPoint.displayName)",
            "覆盖重复: \(overwriteDuplicates)",
            "文件数: \(pendingFiles.count) · 可选: \(selectableFileCount) · 重复: \(duplicateFileCount) · 无数据: \(noDataFileCount) · 失败: \(failedFileCount)"
        ]
        for file in pendingFiles {
            var line = "- \(file.fileName) | \(file.kind.displayName) | \(file.deviceKind.rawValue) | \(file.status.rawValue) | 记录=\(file.expectedRecordCount)"
            if let notice = file.notice { line += " | 提示=\(notice)" }
            if let error = file.errorMessage { line += " | 错误=\(error)" }
            lines.append(line)
        }
        return lines.joined(separator: "\n")
    }

    func toggleSelection(_ id: UUID) {
        guard let index = pendingFiles.firstIndex(where: { $0.id == id }) else { return }
        pendingFiles[index].isSelected.toggle()
    }

    // MARK: - 阶段一：批量预解析

    func stage(urls: [URL], entryPoint: ImportEntryPoint, context: ModelContext) async {
        reset()
        self.entryPoint = entryPoint
        guard !urls.isEmpty else { return }

        let stagingRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("wbattery-import-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: stagingRoot, withIntermediateDirectories: true)
        } catch {
            errorMessage = "无法创建临时目录：\(error.localizedDescription)"
            return
        }
        stagingDirectory = stagingRoot

        var staged: [(name: String, url: URL)] = []
        var copyFailures: [PendingFile] = []

        for source in urls {
            let accessed = source.startAccessingSecurityScopedResource()
            defer { if accessed { source.stopAccessingSecurityScopedResource() } }
            let destination = stagingRoot.appendingPathComponent(source.lastPathComponent)
            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.copyItem(at: source, to: destination)
                staged.append((source.lastPathComponent, destination))
            } catch {
                var failed = PendingFile(
                    fileName: source.lastPathComponent,
                    stagedURL: source,
                    kind: IPSLogParser.classify(fileName: source.lastPathComponent)
                )
                failed.status = .failed
                failed.errorMessage = "无法读取文件：\(error.localizedDescription)"
                copyFailures.append(failed)
            }
        }

        var groups: [String: (sqlite: URL?, wal: URL?, shm: URL?)] = [:]
        var standalone: [(name: String, url: URL)] = []

        for item in staged {
            let lowered = item.name.lowercased()
            let base = Self.sqliteBaseName(item.name)
            if lowered.hasSuffix(".sqlite") || lowered.hasSuffix(".sqlite3") || lowered.hasSuffix(".db") {
                groups[item.name, default: (nil, nil, nil)].sqlite = item.url
            } else if lowered.hasSuffix("-wal") || lowered.hasSuffix(".wal") {
                groups[base, default: (nil, nil, nil)].wal = item.url
            } else if lowered.hasSuffix("-shm") || lowered.hasSuffix(".shm") {
                groups[base, default: (nil, nil, nil)].shm = item.url
            } else {
                standalone.append(item)
            }
        }

        var pending: [PendingFile] = []
        for (name, group) in groups.sorted(by: { $0.key < $1.key }) {
            if let sqlite = group.sqlite {
                var file = PendingFile(fileName: name, stagedURL: sqlite, kind: .sqlite)
                file.walURL = group.wal
                file.shmURL = group.shm
                var companions: [String] = []
                if group.wal != nil { companions.append("\(name)-wal") }
                if group.shm != nil { companions.append("\(name)-shm") }
                file.companionNames = companions
                if group.wal == nil {
                    file.notice = "未检测到 -wal 伴随文件：可能缺少最新几条未落盘记录"
                }
                pending.append(file)
            } else {
                var failed = PendingFile(
                    fileName: name,
                    stagedURL: group.wal ?? group.shm ?? stagingRoot,
                    kind: .sqliteWal
                )
                failed.status = .failed
                failed.errorMessage = "缺少主数据库文件，仅收到 WAL/SHM 伴随文件"
                pending.append(failed)
            }
        }

        for item in standalone {
            var kind = IPSLogParser.classify(fileName: item.name)
            if kind == .unknown {
                kind = FileFormatSniffer.kind(at: item.url, fallbackFileName: item.name)
            }
            var file = PendingFile(fileName: item.name, stagedURL: item.url, kind: kind)
            if kind == .unknown {
                file.status = .failed
                file.errorMessage = "不支持的文件类型（未检测到 SQLite 或 Analytics 日志特征）"
            }
            pending.append(file)
        }

        pending.append(contentsOf: copyFailures)
        pendingFiles = pending
        guard !pendingFiles.isEmpty else {
            stage = .idle
            return
        }

        progressText = "准备解析 \(pendingFiles.count) 个文件…"
        progressValue = 0
        stage = .parsing

        let total = pendingFiles.count
        for index in pendingFiles.indices {
            let file = pendingFiles[index]
            progressText = "正在解析 \(index + 1)/\(total)：\(file.fileName)"
            progressValue = Double(index) / Double(max(total, 1))
            let outcome = await Self.parse(file: file)
            pendingFiles[index].hashes = outcome.hashes
            pendingFiles[index].payload = outcome.payload
            pendingFiles[index].deviceKind = outcome.deviceKind
            pendingFiles[index].status = outcome.status
            pendingFiles[index].errorMessage = outcome.errorMessage
            if let notice = outcome.notice {
                pendingFiles[index].notice = pendingFiles[index].notice ?? notice
            }
            await Task.yield()
        }

        progressValue = 1
        progressText = "解析完成"
        applyDeduplication(context: context)
        // 用户主动选择文件即代表要导入；若全部命中历史哈希，自动切换为覆盖模式，
        // 让「确认导入」始终可用（写入按业务唯一键 upsert，不会重复累加）。
        if selectedFiles.isEmpty, duplicateFileCount > 0 {
            setOverwriteDuplicates(true)
            autoOverwriteApplied = true
        }
        stage = .ready
    }

    private func applyDeduplication(context: ModelContext) {
        let index = Self.fingerprintIndex(context: context)
        for fileIndex in pendingFiles.indices {
            guard pendingFiles[fileIndex].status == .parsedReady,
                  let hashes = pendingFiles[fileIndex].hashes else { continue }
            switch DuplicateDetector.evaluate(
                hashes: hashes,
                fileName: pendingFiles[fileIndex].fileName,
                index: index
            ) {
            case .duplicate:
                pendingFiles[fileIndex].status = .skippedDuplicate
                pendingFiles[fileIndex].notice = "内容哈希与既有导入重复，已自动跳过"
            case .sameNameUpdated:
                pendingFiles[fileIndex].notice = "同名文件内容已更新，确认后将覆盖旧记录"
            case .new:
                break
            }
        }
    }

    private static func fingerprintIndex(context: ModelContext) -> ImportFingerprintIndex {
        var index = ImportFingerprintIndex()
        if let files = try? context.fetch(FetchDescriptor<ImportedFile>()) {
            for file in files where file.status != .failed {
                index.md5Hashes.insert(file.md5Hash)
                index.sha256Hashes.insert(file.sha256Hash)
                index.fileNames.insert(file.fileName)
            }
        }
        if let records = try? context.fetch(FetchDescriptor<BatteryRecord>()) {
            for record in records {
                if let md5 = record.fileMD5 { index.md5Hashes.insert(md5) }
                if let sha = record.legacySHA256 { index.sha256Hashes.insert(sha) }
                index.fileNames.insert(record.fileName)
            }
        }
        return index
    }

    private nonisolated static func parse(file: PendingFile) async -> ParseOutcome {
        await Task.detached(priority: .userInitiated) { () -> ParseOutcome in
            switch file.kind {
            case .sqlite:
                do {
                    let result = try LegacySQLiteImporter.importDatabase(
                        sqliteURL: file.stagedURL,
                        walURL: file.walURL,
                        shmURL: file.shmURL
                    )
                    var payload = Payload()
                    payload.batteryRecords = result.batteryRecords
                    payload.phoneEndurance = result.phoneEnduranceRecords
                    payload.screenOn = result.screenOnRecords
                    payload.watchEndurance = result.watchEnduranceRecords
                    payload.hangFiles = result.hangTraceFiles
                    payload.hangEvents = result.hangTraceEvents
                    payload.healthSnapshots = result.healthSnapshots
                    payload.chargeSessions = result.chargePowerSessions
                    payload.chargeHistories = result.chargePowerHistory
                    payload.manualReset = result.manualResetBaseline
                    payload.fileColors = result.fileColorTags

                    let device = result.batteryRecords.first(where: { $0.deviceKind == .iphone })?.deviceKind
                        ?? result.batteryRecords.first?.deviceKind
                        ?? .unknown
                    let status: ImportedFileStatus = payload.totalRecords > 0 ? .parsedReady : .skippedNoBatteryData
                    return ParseOutcome(
                        hashes: result.fileHashes ?? (try? StreamingHasher.hashFile(at: file.stagedURL)),
                        payload: payload,
                        status: status,
                        deviceKind: device,
                        errorMessage: nil,
                        notice: result.warnings.first == "wal_missing_fallback" ? "缺失 -wal，已按只读快照导入" : nil
                    )
                } catch {
                    return ParseOutcome(
                        hashes: try? StreamingHasher.hashFile(at: file.stagedURL),
                        payload: nil,
                        status: .failed,
                        deviceKind: .unknown,
                        errorMessage: "文件已损坏或不是有效的 SQLite 数据库",
                        notice: nil
                    )
                }

            case .ipsAnalytics, .ipsSession:
                let hashes = try? StreamingHasher.hashFile(at: file.stagedURL)
                do {
                    let summary = try IPSLogParser.parse(fileURL: file.stagedURL, hashes: hashes)
                    if let record = summary.batteryRecord {
                        var payload = Payload()
                        payload.batteryRecords = [record]
                        if let endurance = summary.enduranceRecord {
                            payload.phoneEndurance = [endurance]
                        }
                        return ParseOutcome(
                            hashes: hashes,
                            payload: payload,
                            status: .parsedReady,
                            deviceKind: summary.deviceKind,
                            errorMessage: nil,
                            notice: nil
                        )
                    }
                    return ParseOutcome(
                        hashes: hashes,
                        payload: nil,
                        status: .skippedNoBatteryData,
                        deviceKind: summary.deviceKind,
                        errorMessage: nil,
                        notice: "会话日志，无电池数据"
                    )
                } catch {
                    return ParseOutcome(
                        hashes: hashes,
                        payload: nil,
                        status: .failed,
                        deviceKind: .unknown,
                        errorMessage: "日志解析失败：\(error.localizedDescription)",
                        notice: nil
                    )
                }

            case .sqliteWal, .sqliteShm:
                return ParseOutcome(
                    hashes: try? StreamingHasher.hashFile(at: file.stagedURL),
                    payload: nil,
                    status: .failed,
                    deviceKind: .unknown,
                    errorMessage: "缺少主数据库文件",
                    notice: nil
                )

            case .unknown:
                return ParseOutcome(
                    hashes: nil,
                    payload: nil,
                    status: .failed,
                    deviceKind: .unknown,
                    errorMessage: "不支持的文件类型",
                    notice: nil
                )
            }
        }.value
    }

    // MARK: - 阶段三：事务提交

    @discardableResult
    func commit(context: ModelContext) -> UUID? {
        guard stage == .ready else { return nil }
        stage = .committing
        let batch = ImportBatch(entryPoint: entryPoint)
        context.insert(batch)

        var importedFiles = 0
        var duplicateFiles = 0
        var noDataFiles = 0
        var failedFiles = 0

        for index in pendingFiles.indices {
            let file = pendingFiles[index]
            let importedFile = ImportedFile(
                fileName: file.fileName,
                fileSizeBytes: file.hashes?.sizeBytes ?? 0,
                md5Hash: file.hashes?.md5 ?? "",
                sha256Hash: file.hashes?.sha256 ?? "",
                fileKind: file.kind,
                deviceKind: file.deviceKind,
                status: file.status
            )
            context.insert(importedFile)
            importedFile.batch = batch
            batch.totalFiles += 1

            switch file.status {
            case .parsedReady:
                guard file.isSelected, let payload = file.payload else {
                    importedFile.status = .pending
                    importedFile.errorMessage = "用户取消勾选，未写入"
                    continue
                }
                let count = Self.write(payload, context: context, batch: batch)
                importedFile.parsedRecordCount = count
                importedFile.status = .imported
                pendingFiles[index].status = .imported
                importedFiles += 1
            case .skippedDuplicate:
                duplicateFiles += 1
            case .skippedNoBatteryData:
                noDataFiles += 1
            case .failed:
                importedFile.errorMessage = file.errorMessage
                failedFiles += 1
            case .pending, .imported:
                break
            }
        }

        batch.importedCount = importedFiles
        batch.skippedDuplicateCount = duplicateFiles
        batch.skippedNoDataCount = noDataFiles
        batch.failedCount = failedFiles
        batch.completedAt = Date()
        var notes: [String] = []
        if pendingFiles.contains(where: { ($0.notice ?? "").contains("wal") }) { notes.append("wal_missing_fallback") }
        batch.summaryNote = notes.isEmpty ? nil : notes.joined(separator: ",")

        do {
            try context.save()
        } catch {
            errorMessage = "写入失败：\(error.localizedDescription)"
            stage = .ready
            return nil
        }

        Self.recalculateStability(context: context)
        lastBatchID = batch.batchID
        stage = .finished
        if let stagingDirectory {
            try? FileManager.default.removeItem(at: stagingDirectory)
        }
        stagingDirectory = nil
        return batch.batchID
    }

    private static func write(_ payload: Payload, context: ModelContext, batch: ImportBatch) -> Int {
        var count = 0
        for dto in payload.batteryRecords {
            ModelWriter.upsert(dto, context: context, batch: batch)
            count += 1
        }
        for dto in payload.phoneEndurance {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        for dto in payload.screenOn {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        for dto in payload.watchEndurance {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        var filesByName: [String: HangTraceFileRecord] = [:]
        for dto in payload.hangFiles {
            let record = ModelWriter.upsert(dto, context: context)
            filesByName[record.fileName] = record
            count += 1
        }
        for dto in payload.hangEvents {
            ModelWriter.insert(dto, context: context, filesByNames: filesByName)
            count += 1
        }
        for dto in payload.healthSnapshots {
            ModelWriter.insert(dto, context: context)
            count += 1
        }
        for dto in payload.chargeSessions {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        for dto in payload.chargeHistories {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        if let dto = payload.manualReset {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        for dto in payload.fileColors {
            ModelWriter.upsert(dto, context: context)
            count += 1
        }
        return count
    }

    /// 为缺少设计容量的历史记录补全机型与额定容量（原生日志导入的旧版本没有该字段）。
    static func backfillDesignCapacities(context: ModelContext) {
        guard let records = try? context.fetch(FetchDescriptor<BatteryRecord>()) else { return }
        var changed = false
        for record in records {
            let hasDesign = (record.resolvedDesignCapacity ?? 0) > 0
            let hasName = !(record.deviceModelName ?? "").isEmpty
            guard !hasDesign || !hasName else { continue }
            let resolution = BatteryCapacityCatalog.resolve(
                hardwareIdentifier: record.hardwareIdentifier,
                modelName: record.deviceModelName,
                deviceKind: record.deviceKind,
                ncc: record.nominalChargeCapacity,
                maximumCapacityPercent: record.maximumCapacityPercent
            )
            if !hasDesign, let design = resolution.designCapacity, design > 0 {
                record.resolvedDesignCapacity = design
                record.capacityProfileSource = resolution.source
                changed = true
            }
            if !hasName, let name = resolution.modelName {
                record.deviceModelName = name
                changed = true
            }
            if record.healthPercentage == nil,
               let ncc = record.nominalChargeCapacity,
               let design = record.resolvedDesignCapacity, design > 0 {
                record.healthPercentage = ncc / design * 100
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    /// 导入完成后重算低温异常标记与 30 日稳健稳定分。
    static func recalculateStability(context: ModelContext) {
        backfillDesignCapacities(context: context)
        let descriptor = FetchDescriptor<BatteryRecord>(sortBy: [SortDescriptor(\BatteryRecord.analysisDate)])
        guard let records = try? context.fetch(descriptor), !records.isEmpty else { return }

        let grouped = Dictionary(grouping: records.filter { $0.deviceKind != .unknown }, by: { $0.deviceKindRaw })
        for (_, deviceRecords) in grouped {
            let report = StabilityAnalyzer.analyze(
                points: deviceRecords.map(\.stabilityPoint),
                referenceDate: Date()
            )
            let samplesByDate = Dictionary(
                report.dailySamples.map { ($0.date, $0) },
                uniquingKeysWith: { _, latest in latest }
            )
            for record in deviceRecords {
                record.isThermalFCCAnomaly = report.anomalyDates.contains(record.analysisDate)
                if let sourceDate = report.inheritedAnomalySources[record.analysisDate] {
                    record.thermalAnomalyReason = "当前 MinimumFCC 由 \(PulseFormat.date(sourceDate)) 的低温事件锁死"
                } else {
                    record.thermalAnomalyReason = nil
                }
                if let sample = samplesByDate[record.analysisDate] {
                    record.rolling30dNCCMedian = sample.nominalMedian
                    record.rolling30dNCCMAD = sample.mad
                    record.cellStabilityScore = sample.score
                    record.cellStabilityRank = sample.rank
                }
            }
        }
        try? context.save()
    }

    private static func sqliteBaseName(_ name: String) -> String {
        let lowered = name.lowercased()
        if lowered.hasSuffix("-wal") || lowered.hasSuffix("-shm") {
            return String(name.dropLast(4))
        }
        if lowered.hasSuffix(".wal") || lowered.hasSuffix(".shm") {
            return String(name.dropLast(4))
        }
        return name
    }
}
