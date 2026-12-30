import SwiftUI
import WBatteryShared

struct DataGapDiagnosticsSheet: View {
    let report: GapReport

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(report.deviceStatuses) { status in
                        PulseCard(
                            "\(status.deviceKind.displayName) 记录状态",
                            subtitle: status.lastRecordDate.map { "最新 \(PulseFormat.date($0))" } ?? "暂无记录",
                            accent: PulsePalette.severityColor(status.severity)
                        ) {
                            HStack(spacing: 8) {
                                PulseStatusPill(
                                    text: status.severity.displayName,
                                    tint: PulsePalette.severityColor(status.severity),
                                    symbol: status.severity == .critical ? "exclamationmark.triangle.fill" : "clock"
                                )
                                PulseStatusPill(
                                    text: "\(status.recordCount) 条记录",
                                    tint: PulsePalette.secondaryText,
                                    symbol: "list.bullet"
                                )
                                if let days = status.daysSinceLast {
                                    PulseStatusPill(text: "\(days) 天未更新", tint: PulsePalette.amber)
                                }
                            }
                            Text(checklist(for: status.deviceKind))
                                .font(.caption)
                                .foregroundStyle(PulsePalette.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let lag = report.pairedLagDescription {
                        PulseCard("双端落差", subtitle: "iPhone 与 Apple Watch 记录时间对齐", accent: PulsePalette.indigo) {
                            Text(lag)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(PulsePalette.primaryText)
                            Text("Apple Watch 的分析日志需要同时在 iPhone 的「分析与改进」中开启共享，并保持蓝牙配对；如果此前依赖第三方 App 导出，请检查其是否仍在使用。")
                                .font(.caption)
                                .foregroundStyle(PulsePalette.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    PulseCard("序列内部缺口", subtitle: "间隔 ≥ 2 天的记录断点", accent: PulsePalette.amber) {
                        if report.sequenceGaps.isEmpty {
                            PulseEmptyState(symbol: "checkmark.circle", title: "没有明显缺口", message: "记录序列连续。")
                        } else {
                            ForEach(report.sequenceGaps.prefix(8)) { gapItem in
                                HStack {
                                    Text(gapItem.deviceKind.compactDisplayName)
                                        .font(.caption)
                                        .foregroundStyle(PulsePalette.secondaryText)
                                        .frame(width: 34, alignment: .leading)
                                    Text("\(PulseFormat.date(gapItem.from)) → \(PulseFormat.date(gapItem.to))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(PulsePalette.primaryText)
                                    Spacer()
                                    PulseStatusPill(text: "\(gapItem.days) 天", tint: gapItem.days >= 7 ? PulsePalette.coral : PulsePalette.amber)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("数据中断诊断")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func checklist(for device: DeviceKind) -> String {
        if device == .watch {
            return "① 检查 Apple Watch 是否与 iPhone 正常配对并同步；② 设置 → 隐私与安全性 → 分析与改进，确认「共享 iPhone 与手表分析」已开启；③ 若此前依赖第三方 App 导入，检查其是否仍在使用；④ 在「分析数据」中找到 .0003.ips.ca.synced 手表日志，点分享直接导入 W Battery。"
        }
        return "① 检查「共享 iPhone 分析」是否开启；② 设置 → 隐私与安全性 → 分析与改进 → 分析数据；③ 搜索 Analytics- 并分享最新日报到 W Battery；④ 若刚恢复出厂或换机，历史记录需要重新导入旧数据库。"
    }
}
