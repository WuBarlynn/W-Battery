import SwiftUI
import Charts
import WBatteryShared

struct ThermalAnomalySheet: View {
    let deviceKind: DeviceKind
    let anomalies: [ThermalFCCAnomaly]
    let points: [StabilityPoint]

    @Environment(\.dismiss) private var dismiss

    private var fccSeries: [StabilityPoint] {
        points.filter { ($0.minimumFCC ?? 0) > 0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    PulseCard("为什么会「假劣化」", subtitle: "电量计芯片的历史极小值锁存机制", accent: PulsePalette.ice) {
                        Text("MinimumFCC 与 MinimumTemperature 是历史单调极小值：一旦在低温下瞬间刷新，回温后也不会恢复。旧算法直接用 MaximumFCC − MinimumFCC 评定稳定性，会让一次寒潮永久拉低评分，而同期 NominalChargeCapacity 其实保持稳定。")
                            .font(.caption)
                            .foregroundStyle(PulsePalette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            PulseStatusPill(text: "温度门控 ≤ −2 °C 且 < 15 °C", tint: PulsePalette.ice)
                            PulseStatusPill(text: "合理性 MinFCC/NCC < 0.85", tint: PulsePalette.indigo)
                        }
                    }

                    if fccSeries.count >= 2 {
                        PulseCard("MinimumFCC 轨迹与异常点", accent: PulsePalette.ice) {
                            Chart {
                                ForEach(fccSeries, id: \.date) { point in
                                    LineMark(
                                        x: .value("日期", point.date),
                                        y: .value("MinFCC", point.minimumFCC ?? 0)
                                    )
                                    .foregroundStyle(PulsePalette.cyan)
                                    .interpolationMethod(.monotone)
                                }
                                ForEach(anomalies) { anomaly in
                                    PointMark(
                                        x: .value("日期", anomaly.date),
                                        y: .value("MinFCC", anomaly.minimumFCC)
                                    )
                                    .symbolSize(80)
                                    .foregroundStyle(PulsePalette.ice)
                                    PointMark(
                                        x: .value("日期", anomaly.date),
                                        y: .value("MinFCC", anomaly.minimumFCC)
                                    )
                                    .annotation(position: .top) {
                                        Text(PulseFormat.monthDay(anomaly.date))
                                            .font(.caption2)
                                            .foregroundStyle(PulsePalette.ice)
                                    }
                                }
                            }
                            .frame(height: 180)
                            .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel().font(.caption2) } }
                        }
                    }

                    if anomalies.isEmpty {
                        PulseCard("暂无低温异常", accent: PulsePalette.emerald) {
                            PulseEmptyState(symbol: "checkmark.seal", title: "未检测到低温触发的极值刷新", message: "当前设备的 MinimumFCC 变化符合正常老化或样本不足，无需处理。")
                        }
                    } else {
                        ForEach(anomalies) { anomaly in
                            PulseCard(
                                "\(PulseFormat.date(anomaly.date)) 低温事件",
                                subtitle: "MinFCC \(anomaly.previousMinimumFCC) → \(anomaly.minimumFCC) mAh",
                                accent: PulsePalette.ice
                            ) {
                                HStack(spacing: 8) {
                                    PulseStatusPill(
                                        text: "下降 \(abs(anomaly.delta)) mAh",
                                        tint: PulsePalette.coral,
                                        symbol: "arrow.down.right"
                                    )
                                    if let temp = anomaly.minimumTemperatureC {
                                        PulseStatusPill(text: PulseFormat.temperature(temp), tint: PulsePalette.ice, symbol: "thermometer.snowflake")
                                    }
                                    if let drop = anomaly.temperatureDropC {
                                        PulseStatusPill(text: "ΔT \(PulseFormat.signed(drop, digits: 1, suffix: " °C"))", tint: PulsePalette.indigo)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(anomaly.reasons, id: \.self) { reason in
                                        HStack(alignment: .top, spacing: 6) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption2)
                                                .foregroundStyle(PulsePalette.ice)
                                            Text(reason)
                                                .font(.caption)
                                                .foregroundStyle(PulsePalette.secondaryText)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("低温极值溯源")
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
}
