import Foundation
import SwiftData
import WBatteryShared

/// DTO → SwiftData 的写入与覆盖逻辑（去重以业务唯一键为准）。
@MainActor
enum ModelWriter {
    @discardableResult
    static func upsert(_ dto: BatteryRecordDTO, context: ModelContext, batch: ImportBatch?) -> BatteryRecord {
        let key = dto.compositeKey
        var descriptor = FetchDescriptor<BatteryRecord>(predicate: #Predicate { $0.compositeKey == key })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.apply(dto)
            if let batch { existing.importBatch = batch }
            return existing
        }
        let record = BatteryRecord(dto: dto)
        record.importBatch = batch
        context.insert(record)
        return record
    }

    @discardableResult
    static func upsert(_ dto: PhoneEnduranceDTO, context: ModelContext) -> PhoneEnduranceRecord {
        let name = dto.fileName
        var descriptor = FetchDescriptor<PhoneEnduranceRecord>(predicate: #Predicate { $0.fileName == name })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.apply(dto)
            return existing
        }
        let record = PhoneEnduranceRecord(dto: dto)
        context.insert(record)
        return record
    }

    @discardableResult
    static func upsert(_ dto: ScreenOnEnduranceDTO, context: ModelContext) -> ScreenOnEnduranceRecord {
        let name = dto.fileName
        var descriptor = FetchDescriptor<ScreenOnEnduranceRecord>(predicate: #Predicate { $0.fileName == name })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.apply(dto)
            return existing
        }
        let record = ScreenOnEnduranceRecord(dto: dto)
        context.insert(record)
        return record
    }

    @discardableResult
    static func upsert(_ dto: WatchEnduranceDTO, context: ModelContext) -> WatchEnduranceRecord {
        let name = dto.fileName
        var descriptor = FetchDescriptor<WatchEnduranceRecord>(predicate: #Predicate { $0.fileName == name })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.apply(dto)
            return existing
        }
        let record = WatchEnduranceRecord(dto: dto)
        context.insert(record)
        return record
    }

    @discardableResult
    static func upsert(_ dto: HangTraceFileDTO, context: ModelContext) -> HangTraceFileRecord {
        let name = dto.fileName
        var descriptor = FetchDescriptor<HangTraceFileRecord>(predicate: #Predicate { $0.fileName == name })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.apply(dto)
            return existing
        }
        let record = HangTraceFileRecord(dto: dto)
        context.insert(record)
        return record
    }

    static func insert(_ dto: HangTraceEventDTO, context: ModelContext, filesByNames: [String: HangTraceFileRecord]) {
        let key = dto.uniqueKey
        var descriptor = FetchDescriptor<HangTraceEvent>(predicate: #Predicate { $0.uniqueKey == key })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.analysisDate = dto.analysisDate
            return
        }
        let event = HangTraceEvent(dto: dto)
        context.insert(event)
    }

    static func insert(_ dto: HealthHistoryDTO, context: ModelContext) {
        let snapshot = HealthHistorySnapshot(dto: dto)
        context.insert(snapshot)
    }

    static func upsert(_ dto: ChargePowerSessionDTO, context: ModelContext) {
        let sessionID = dto.sessionID
        var descriptor = FetchDescriptor<ChargePowerSession>(predicate: #Predicate { $0.sessionID == sessionID })
        descriptor.fetchLimit = 1
        var session: ChargePowerSession
        if let existing = try? context.fetch(descriptor).first {
            existing.apply(dto)
            session = existing
        } else {
            session = ChargePowerSession(dto: dto)
            context.insert(session)
        }
        let existingKeys = Set(session.samples.map(\.sampleKey))
        for sampleDTO in dto.samples {
            let key = "\(sampleDTO.sessionID)|\(sampleDTO.timestamp.timeIntervalSince1970)"
            if existingKeys.contains(key) { continue }
            let sample = ChargePowerSample(dto: sampleDTO)
            context.insert(sample)
            sample.session = session
            session.samples.append(sample)
        }
    }

    static func upsert(_ dto: ChargePowerHistoryDTO, context: ModelContext) {
        let historyID = dto.historyID
        var descriptor = FetchDescriptor<ChargePowerHistory>(predicate: #Predicate { $0.historyID == historyID })
        descriptor.fetchLimit = 1
        if (try? context.fetch(descriptor).first) != nil { return }
        context.insert(ChargePowerHistory(dto: dto))
    }

    static func upsert(_ dto: ManualResetBaselineDTO, context: ModelContext) {
        var descriptor = FetchDescriptor<ManualResetBaseline>()
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.resetAt = dto.resetAt
            existing.overviewModelName = dto.overviewModelName
            existing.overviewStartDate = dto.overviewStartDate
            existing.overviewEndDate = dto.overviewEndDate
            existing.overviewFileCount = dto.overviewFileCount
            existing.overviewStartHealth = dto.overviewStartHealth
            existing.overviewEndHealth = dto.overviewEndHealth
            existing.overviewPercentile = dto.overviewPercentile
            existing.overviewRankedAt = dto.overviewRankedAt
            return
        }
        context.insert(ManualResetBaseline(dto: dto))
    }

    static func upsert(_ dto: FileColorTagDTO, context: ModelContext) {
        let name = dto.fileName
        var descriptor = FetchDescriptor<FileColorTag>(predicate: #Predicate { $0.fileName == name })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.hue = dto.hue
            existing.saturation = dto.saturation
            existing.brightness = dto.brightness
            existing.note = dto.note
            return
        }
        context.insert(FileColorTag(dto: dto))
    }
}
