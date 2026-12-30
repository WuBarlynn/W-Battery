import SwiftUI
import SwiftData
import Charts
import WBatteryShared

struct HangTraceView: View {
    @Query private var files: [HangTraceFileRecord]
    @Query(sort: \HangTraceEvent.analysisDate, order: .reverse) private var events: [HangTraceEvent]

    private var coverage: Double {
        guard !files.isEmpty else { return 0 }
        let covered = files.filter { $0.hasHangTracerData }.count
        return Double(covered) / Double(files.count)
    }

    private var groupedEvents: [(name: String, count: Int, level: String)] {
        var counts: [String: (Int, String)] = [:]
        for event in events {
            let key = event.appName ?? event.bundleID ?? "未知应用"
            var entry = counts[key] ?? (0, event.thermalPressureLevel ?? "nominal")
            entry.0 += 1
            counts[key] = entry
        }
        return counts.map { (name: $0.key, count: $0.value.0, level: $0.value.1) }
            .sorted { $0.count > $1.count }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PulseCard("卡顿日志覆盖率", subtitle: "hang_data_file", accent: PulsePalette.coral) {
                    HStack(spacing: 10) {
                        PulseMetric(label: "已扫描日志", value: "\(files.count)", unit: "份")
                        PulseMetric(label: "含 Tracer 数据", value: "\(files.filter { $0.hasHangTracerData }.count)", unit: "份")
                        PulseMetric(
                            label: "覆盖率",
                            value: String(format: "%.1f", coverage * 100),
                            unit: "%",
                            tint: coverage > 0 ? PulsePalette.emerald : PulsePalette.secondaryText
                        )
                    }
                }

                if events.isEmpty {
                    PulseCard("应用卡顿事件", accent: PulsePalette.emerald) {
                        PulseEmptyState(
                            symbol: "checkmark.shield",
                            title: "未检测到应用卡顿事件",
                            message: "已核查 \(files.count) 份日志，hang_data 表为空。"
                        )
                    }
                } else {
                    PulseCard("按应用分组的卡顿次数", accent: PulsePalette.coral) {
                        Chart {
                            ForEach(groupedEvents, id: \.name) { item in
                                BarMark(
                                    x: .value("次数", item.count),
                                    y: .value("应用", item.name)
                                )
                                .foregroundStyle(levelColor(item.level))
                                .cornerRadius(4)
                            }
                        }
                        .chartXAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                        .chartYAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                        .frame(height: CGFloat(groupedEvents.count) * 32 + 16)

                        HStack(spacing: 10) {
                            legendDot(color: PulsePalette.coral, text: "serious/critical")
                            legendDot(color: PulsePalette.amber, text: "fair")
                            legendDot(color: PulsePalette.emerald, text: "nominal")
                        }
                    }

                    PulseCard("事件明细", accent: PulsePalette.indigo) {
                        VStack(spacing: 0) {
                            ForEach(events.prefix(40)) { event in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(levelColor(event.thermalPressureLevel ?? "nominal"))
                                        .frame(width: 7, height: 7)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(event.appName ?? event.bundleID ?? "未知")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(PulsePalette.primaryText)
                                        Text("\(event.hangType ?? "—") · \(event.bucketedDuration ?? "—")")
                                            .font(.caption2)
                                            .foregroundStyle(PulsePalette.secondaryText)
                                    }
                                    Spacer()
                                    Text(PulseFormat.date(event.analysisDate))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(PulsePalette.tertiaryText)
                                }
                                .padding(.vertical, 7)
                                if event.id != events.prefix(40).last?.id {
                                    Divider().opacity(0.35)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(PulsePalette.pageBackground)
        .navigationTitle("系统卡顿追踪")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func levelColor(_ level: String) -> Color {
        switch level.lowercased() {
        case "serious", "critical": return PulsePalette.coral
        case "fair": return PulsePalette.amber
        default: return PulsePalette.emerald
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.caption2).foregroundStyle(PulsePalette.secondaryText)
        }
    }
}
