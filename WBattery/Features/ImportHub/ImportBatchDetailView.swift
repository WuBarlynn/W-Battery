import SwiftUI
import WBatteryShared

struct ImportBatchDetailView: View {
    let batch: ImportBatch

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PulseCard("批次摘要", subtitle: batch.batchID.uuidString, accent: PulsePalette.cyan) {
                    HStack(spacing: 10) {
                        PulseMetric(label: "文件数", value: "\(batch.totalFiles)")
                        PulseMetric(label: "成功", value: "\(batch.importedCount)", tint: PulsePalette.emerald)
                        PulseMetric(label: "重复", value: "\(batch.skippedDuplicateCount)", tint: PulsePalette.amber)
                    }
                    HStack(spacing: 10) {
                        PulseMetric(label: "无电池数据", value: "\(batch.skippedNoDataCount)", tint: PulsePalette.secondaryText)
                        PulseMetric(label: "失败", value: "\(batch.failedCount)", tint: PulsePalette.coral)
                        PulseMetric(label: "入口", value: batch.entryPoint.displayName, tint: PulsePalette.indigo)
                    }
                    Text("创建 \(PulseFormat.dateTime(batch.createdAt)) · 完成 \(PulseFormat.dateTime(batch.completedAt))")
                        .font(.caption2)
                        .foregroundStyle(PulsePalette.secondaryText)
                    if let note = batch.summaryNote {
                        Text("摘要标记：\(note)")
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.amber)
                    }
                }

                PulseCard("逐文件结果", accent: PulsePalette.indigo) {
                    VStack(spacing: 0) {
                        ForEach(batch.sortedFiles) { file in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .top) {
                                    Text(file.fileName)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(PulsePalette.primaryText)
                                        .lineLimit(2)
                                    Spacer(minLength: 8)
                                    PulseStatusPill(text: file.status.displayName, tint: color(file.status))
                                }
                                HStack(spacing: 5) {
                                    PulseStatusPill(text: file.fileKind.displayName, tint: PulsePalette.secondaryText)
                                    if file.deviceKind != .unknown {
                                        PulseStatusPill(text: file.deviceKind.displayName, tint: PulsePalette.deviceColor(file.deviceKind))
                                    }
                                    if file.parsedRecordCount > 0 {
                                        PulseStatusPill(text: "\(file.parsedRecordCount) 条", tint: PulsePalette.cyan)
                                    }
                                    PulseStatusPill(text: PulseFormat.bytes(file.fileSizeBytes), tint: PulsePalette.tertiaryText)
                                }
                                if let error = file.errorMessage, !error.isEmpty {
                                    Text(error)
                                        .font(.caption2)
                                        .foregroundStyle(PulsePalette.coral)
                                }
                            }
                            .padding(.vertical, 8)
                            if file.id != batch.sortedFiles.last?.id {
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(PulsePalette.pageBackground)
        .navigationTitle("批次详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func color(_ status: ImportedFileStatus) -> Color {
        switch status {
        case .imported: return PulsePalette.emerald
        case .skippedDuplicate: return PulsePalette.amber
        case .skippedNoBatteryData: return PulsePalette.secondaryText
        case .failed: return PulsePalette.coral
        case .parsedReady: return PulsePalette.cyan
        case .pending: return PulsePalette.tertiaryText
        }
    }
}
