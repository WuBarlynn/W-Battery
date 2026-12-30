import Foundation
import SwiftData
import WBatteryShared

@Model
final class HangTraceFileRecord {
    @Attribute(.unique) var fileName: String = ""
    var hasHangTracerData: Bool = false
    var recordCount: Int = 0
    var groupedPayloadJSON: String = "[]"
    var payloadJSON: String = "[]"
    var updatedAt: Date = Date(timeIntervalSince1970: 0)

    @Relationship(deleteRule: .cascade, inverse: \HangTraceEvent.file)
    var events: [HangTraceEvent] = []

    init(dto: HangTraceFileDTO) {
        fileName = dto.fileName
        hasHangTracerData = dto.hasHangTracerData
        recordCount = dto.recordCount
        groupedPayloadJSON = dto.groupedPayloadJSON
        payloadJSON = dto.payloadJSON
        updatedAt = dto.updatedAt
    }

    func apply(_ dto: HangTraceFileDTO) {
        fileName = dto.fileName
        hasHangTracerData = dto.hasHangTracerData
        recordCount = dto.recordCount
        groupedPayloadJSON = dto.groupedPayloadJSON
        payloadJSON = dto.payloadJSON
        updatedAt = dto.updatedAt
    }
}

@Model
final class HangTraceEvent {
    @Attribute(.unique) var uniqueKey: String = ""
    var bundleID: String?
    var appName: String?
    var hangType: String?
    var thermalPressureLevel: String?
    var bucketedDuration: String?
    var timestampText: String?
    var analysisDate: Date = Date(timeIntervalSince1970: 0)

    var file: HangTraceFileRecord?

    init(dto: HangTraceEventDTO) {
        uniqueKey = dto.uniqueKey
        bundleID = dto.bundleID
        appName = dto.appName
        hangType = dto.hangType
        thermalPressureLevel = dto.thermalPressureLevel
        bucketedDuration = dto.bucketedDuration
        timestampText = dto.timestampText
        analysisDate = dto.analysisDate
    }
}
