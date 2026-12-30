import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, .plainText] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
enum BackupExporter {
    static func jsonDocument(context: ModelContext) -> BackupDocument {
        var payload: [String: Any] = [:]
        payload["exportedAt"] = ISO8601DateFormatter().string(from: Date())
        payload["app"] = "W Battery"
        payload["version"] = "1.0.0"

        let battery = (try? context.fetch(FetchDescriptor<BatteryRecord>())) ?? []
        payload["batteryRecords"] = battery.map { record in
            [
                "deviceKind": record.deviceKindRaw,
                "fileName": record.fileName,
                "analysisDate": ISO8601DateFormatter().string(from: record.analysisDate),
                "nominalChargeCapacity": record.nominalChargeCapacity as Any,
                "healthPercentage": record.healthPercentage as Any,
                "cycleCount": record.cycleCount as Any,
                "minimumFCC": record.minimumFCC as Any,
                "maximumFCC": record.maximumFCC as Any,
                "minimumTemperatureC": record.minimumTemperatureC as Any,
                "cellStabilityScore": record.cellStabilityScore as Any,
                "cellStabilityRank": record.cellStabilityRank as Any,
                "isThermalFCCAnomaly": record.isThermalFCCAnomaly,
                "resolvedDesignCapacity": record.resolvedDesignCapacity as Any
            ] as [String: Any]
        }

        let phoneEndurance = (try? context.fetch(FetchDescriptor<PhoneEnduranceRecord>())) ?? []
        payload["phoneEndurance"] = phoneEndurance.map { record in
            [
                "fileName": record.fileName,
                "analysisDate": ISO8601DateFormatter().string(from: record.analysisDate),
                "score": record.score as Any,
                "grade": record.grade as Any,
                "screenOnUnpluggedHours": record.screenOnUnpluggedHours as Any
            ] as [String: Any]
        }

        let watchEndurance = (try? context.fetch(FetchDescriptor<WatchEnduranceRecord>())) ?? []
        payload["watchEndurance"] = watchEndurance.map { record in
            [
                "fileName": record.fileName,
                "analysisDate": ISO8601DateFormatter().string(from: record.analysisDate),
                "unpluggedDurationSeconds": record.unpluggedDurationSeconds as Any,
                "cycleCount": record.cycleCount as Any
            ] as [String: Any]
        }

        let batches = (try? context.fetch(FetchDescriptor<ImportBatch>())) ?? []
        payload["importBatches"] = batches.count

        let data = (try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])) ?? Data()
        return BackupDocument(data: data)
    }

    static func csvDocument(records: [BatteryRecord]) -> BackupDocument {
        var lines: [String] = [
            "device,fileName,analysisDate,nominalChargeCapacity,healthPercentage,cycleCount,minimumTemperatureC,averageTemperatureC,maximumTemperatureC,minimumFCC,maximumFCC,qmaxCell0,cellStabilityScore,cellStabilityRank,isThermalFCCAnomaly"
        ]
        let formatter = ISO8601DateFormatter()
        for record in records.sorted(by: { $0.analysisDate > $1.analysisDate }) {
            var fields: [String] = []
            fields.append(record.deviceKindRaw)
            fields.append(escape(record.fileName))
            fields.append(formatter.string(from: record.analysisDate))
            fields.append(record.nominalChargeCapacity.map { String(format: "%.3f", $0) } ?? "")
            fields.append(record.resolvedHealthPercentage.map { String(format: "%.4f", $0) } ?? "")
            fields.append(record.cycleCount.map { String($0) } ?? "")
            fields.append(record.minimumTemperatureC.map { String(format: "%.1f", $0) } ?? "")
            fields.append(record.averageTemperatureC.map { String(format: "%.1f", $0) } ?? "")
            fields.append(record.maximumTemperatureC.map { String(format: "%.1f", $0) } ?? "")
            fields.append(record.minimumFCC.map { String($0) } ?? "")
            fields.append(record.maximumFCC.map { String($0) } ?? "")
            fields.append(record.qmaxCell0.map { String($0) } ?? "")
            fields.append(record.cellStabilityScore.map { String(format: "%.2f", $0) } ?? "")
            fields.append(record.cellStabilityRank ?? "")
            fields.append(record.isThermalFCCAnomaly ? "true" : "false")
            lines.append(fields.joined(separator: ","))
        }
        let text = lines.joined(separator: "\n")
        return BackupDocument(data: Data(text.utf8))
    }

    private static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
