import SwiftUI
import SwiftData
import Charts
import WBatteryShared

struct ChargePowerView: View {
    @Query(sort: \ChargePowerSession.startTime, order: .reverse) private var sessions: [ChargePowerSession]
    @Query(sort: \ChargePowerHistory.startTime, order: .reverse) private var histories: [ChargePowerHistory]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if sessions.isEmpty {
                    PulseCard("充电功率会话", subtitle: "charge_power_session / sample / history", accent: PulsePalette.amber) {
                        PulseEmptyState(
                            symbol: "bolt.badge.clock",
                            title: "暂无充电功率数据",
                            message: "导入含 charge_power_session / sample / history 的数据库后自动展示峰值功率、平滑曲线与置信度。"
                        )
                    }
                } else {
                    ForEach(sessions) { session in
                        sessionCard(session)
                    }
                }

                if !histories.isEmpty {
                    PulseCard("历史充电峰值", subtitle: "charge_power_history", accent: PulsePalette.indigo) {
                        Chart {
                            ForEach(histories) { history in
                                BarMark(
                                    x: .value("日期", history.startTime),
                                    y: .value("峰值功率", history.peakPowerW)
                                )
                                .foregroundStyle(PulsePalette.indigo.gradient)
                                .cornerRadius(4)
                            }
                        }
                        .frame(height: 160)
                        .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel().font(.caption2) } }

                        VStack(spacing: 6) {
                            ForEach(histories.prefix(6)) { history in
                                HStack {
                                    Text(PulseFormat.dateTime(history.startTime))
                                        .font(.caption)
                                        .foregroundStyle(PulsePalette.secondaryText)
                                    Spacer()
                                    Text(String(format: "%.1f W · %.0f 分钟", history.peakPowerW, history.durationSeconds / 60))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(PulsePalette.primaryText)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(PulsePalette.pageBackground)
        .navigationTitle("充电功率")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sessionCard(_ session: ChargePowerSession) -> some View {
        let samples = session.sortedSamples
        return PulseCard(
            "会话 \(session.sessionID)",
            subtitle: PulseFormat.dateTime(session.startTime),
            accent: PulsePalette.amber
        ) {
            HStack(spacing: 10) {
                PulseMetric(
                    label: "峰值功率",
                    value: PulseFormat.number(session.peakPowerW, digits: 2),
                    unit: "W",
                    tint: PulsePalette.amber
                )
                PulseMetric(label: "时长", value: String(format: "%.0f 分钟", session.durationHours * 60))
                PulseMetric(
                    label: "电量区间",
                    value: "\(PulseFormat.number(samples.first?.batteryLevel, digits: 0))% → \(PulseFormat.number(samples.last?.batteryLevel, digits: 0))%"
                )
            }

            if samples.isEmpty {
                PulseEmptyState(symbol: "chart.xyaxis.line", title: "该会话没有采样点", message: "仅展示会话级汇总。")
            } else {
                Chart {
                    ForEach(samples) { sample in
                        if let smoothed = sample.smoothedW {
                            LineMark(
                                x: .value("时间", sample.timestamp),
                                y: .value("功率", smoothed)
                            )
                            .foregroundStyle(PulsePalette.amber)
                            .lineStyle(StrokeStyle(lineWidth: 1.8))
                        }
                        if let avg = sample.avg5minW {
                            LineMark(
                                x: .value("时间", sample.timestamp),
                                y: .value("5 分钟均值", avg)
                            )
                            .foregroundStyle(PulsePalette.cyan)
                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                        }
                        if let raw = sample.rawW {
                            PointMark(
                                x: .value("时间", sample.timestamp),
                                y: .value("原始", raw)
                            )
                            .symbolSize(10)
                            .foregroundStyle(PulsePalette.secondaryText.opacity(0.5))
                        }
                    }
                }
                .frame(height: 200)
                .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { AxisValueLabel().font(.caption2) } }

                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        Circle().fill(PulsePalette.amber).frame(width: 7, height: 7)
                        Text("平滑功率").font(.caption2).foregroundStyle(PulsePalette.secondaryText)
                    }
                    HStack(spacing: 4) {
                        Circle().fill(PulsePalette.cyan).frame(width: 7, height: 7)
                        Text("5 分钟均值").font(.caption2).foregroundStyle(PulsePalette.secondaryText)
                    }
                    Spacer()
                    if let confidence = samples.compactMap({ $0.confidence }).last {
                        PulseStatusPill(text: String(format: "置信度 %.2f", confidence), tint: PulsePalette.indigo)
                    }
                }
            }
        }
    }
}
