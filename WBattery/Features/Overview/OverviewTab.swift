import SwiftUI
import SwiftData
import Charts
import WBatteryShared

struct OverviewTab: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query(sort: \BatteryRecord.analysisDate, order: .reverse) private var records: [BatteryRecord]
    @Query private var phoneEndurance: [PhoneEnduranceRecord]
    @Query private var watchEndurance: [WatchEnduranceRecord]
    @Query private var baselines: [ManualResetBaseline]

    @State private var activeSheet: OverviewSheet?

    private var dataset: DeviceDataset {
        DeviceDataset(deviceKind: appState.selectedDevice, records: records)
    }

    private var gapReport: GapReport {
        GapComputation(records: records).report
    }

    private var latestPhoneEndurance: PhoneEnduranceRecord? {
        phoneEndurance.sorted { $0.analysisDate > $1.analysisDate }.first
    }

    private var latestWatchEndurance: WatchEnduranceRecord? {
        watchEndurance.sorted { $0.analysisDate > $1.analysisDate }.first
    }

    var body: some View {
        @Bindable var appState = appState
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    headerControls(selection: $appState.selectedDevice)

                    if gapReport.overallSeverity != .ok {
                        coherenceBanner
                    }

                    if dataset.latest == nil {
                        PulseCard("还没有 (appState.selectedDevice.displayName) 记录", subtitle: "导入 BatteryData.sqlite 或分析日志后自动生成", accent: PulsePalette.amber) {
                            PulseEmptyState(
                                symbol: "tray.and.arrow.down",
                                title: "暂无数据",
                                message: "前往「导入与档案」选择 BatteryData.sqlite（含 -wal/-shm）或 Analytics-*.ips.ca.synced 日志。"
                            )
                        }
                    } else {
                        healthHeroCard
                        stabilityCard
                        cellMetricsCard
                        baselineCard
                        enduranceSummaryCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("W Battery")
            .navigationBarTitleDisplayMode(.large)
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .thermal:
                    ThermalAnomalySheet(
                        deviceKind: appState.selectedDevice,
                        anomalies: dataset.stability.anomalies,
                        points: dataset.points
                    )
                case .gap:
                    DataGapDiagnosticsSheet(report: gapReport)
                }
            }
        }
    }

    private func headerControls(selection: Binding<DeviceKind>) -> some View {
        HStack(spacing: 12) {
            PulseDeviceSwitcher(selection: selection)
            Spacer(minLength: 0)
            PulseStatusPill(
                text: "\(dataset.records.count) 条记录",
                tint: PulsePalette.secondaryText,
                symbol: "calendar"
            )
        }
        .padding(.top, 4)
    }

    // MARK: - C-01 数据连贯性横幅

    private var coherenceBanner: some View {
        let severity = gapReport.overallSeverity
        return Button {
            activeSheet = .gap
        } label: {
            HStack(spacing: 12) {
                Image(systemName: severity == .critical ? "exclamationmark.triangle.fill" : "clock.badge.exclamationmark")
                    .font(.title3)
                    .foregroundStyle(PulsePalette.severityColor(severity))
                VStack(alignment: .leading, spacing: 3) {
                    Text(severity == .critical ? "检测到数据中断" : "数据可能不及时")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PulsePalette.primaryText)
                    Text(gapSummaryText)
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PulsePalette.tertiaryText)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(PulsePalette.severityColor(severity).opacity(0.12))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("查看数据中断诊断")
    }

    private var gapSummaryText: String {
        var parts: [String] = []
        for status in gapReport.deviceStatuses where status.severity != .ok {
            if let days = status.daysSinceLast {
                parts.append("\(status.deviceKind.displayName) 已 \(days) 天未更新")
            }
        }
        if let lag = gapReport.pairedLagDescription {
            parts.append(lag)
        }
        return parts.isEmpty ? "点击查看诊断清单" : parts.joined(separator: " · ")
    }

    // MARK: - C-02 核心健康度主卡

    private var healthHeroCard: some View {
        let latest = dataset.latest
        let health = latest?.resolvedHealthPercentage
        let chartValue = health?.clampedHealthFraction ?? 0
        return PulseCard(
            "核心健康度",
            subtitle: "真实容量口径：NCC / 设计容量",
            accent: PulsePalette.healthColor(health)
        ) {
            HStack(alignment: .center, spacing: 16) {
                Chart {
                    SectorMark(
                        angle: .value("健康", chartValue),
                        innerRadius: .ratio(0.72),
                        angularInset: 3
                    )
                    .cornerRadius(8)
                    .foregroundStyle(PulsePalette.healthColor(health))
                    SectorMark(
                        angle: .value("余量", max(0.001, 1 - chartValue)),
                        innerRadius: .ratio(0.72)
                    )
                    .foregroundStyle(PulsePalette.insetBackground)
                }
                .frame(width: 148, height: 148)
                .chartLegend(.hidden)
                .overlay {
                    VStack(spacing: 2) {
                        Text(PulseFormat.percent(health, digits: 1))
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(PulsePalette.primaryText)
                        Text("真实健康度")
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    PulseMetric(
                        label: "系统健康度",
                        value: PulseFormat.number(latest?.maximumCapacityPercent, digits: 0),
                        unit: "%",
                        caption: "设置页口径（可超 100%）"
                    )
                    PulseMetric(
                        label: "当前 NCC",
                        value: PulseFormat.number(latest?.nominalChargeCapacity, digits: 0),
                        unit: "mAh",
                        caption: "设计容量 \(PulseFormat.number(latest?.effectiveDesignCapacity, digits: 0)) mAh"
                    )
                    HStack(spacing: 6) {
                        PulseStatusPill(text: "\(PulseFormat.int(latest?.cycleCount)) 次循环", tint: PulsePalette.indigo, symbol: "arrow.triangle.2.circlepath")
                        if let delta = dataset.healthDelta {
                            PulseStatusPill(
                                text: PulseFormat.signed(delta, digits: 2, suffix: "%"),
                                tint: delta >= 0 ? PulsePalette.emerald : PulsePalette.coral,
                                symbol: delta >= 0 ? "arrow.up.right" : "arrow.down.right"
                            )
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                PulseStatusPill(text: latest?.deviceModelName ?? latest?.deviceKind.displayName ?? "—", tint: PulsePalette.cyan, symbol: "iphone")
                PulseStatusPill(text: PulseFormat.date(latest?.analysisDate), tint: PulsePalette.secondaryText, symbol: "calendar")
                if latest?.batterySerialChanged == 1 {
                    PulseStatusPill(text: "电池已更换", tint: PulsePalette.amber, symbol: "wrench.and.screwdriver")
                }
            }
        }
    }

    // MARK: - C-03 双轨稳定性主卡

    private var stabilityCard: some View {
        let stability = dataset.stability
        let score = stability.latestScore
        let rank = stability.latestRank
        return PulseCard(
            "双轨稳定性",
            subtitle: "历史极值轨迹 与 近 30 天真实波动 分离",
            accent: PulsePalette.stabilityColor(rank: rank)
        ) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("近期真实稳定分")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(PulseFormat.number(score, digits: 1))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(PulsePalette.stabilityColor(rank: rank))
                        Text(rank ?? "—")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(PulsePalette.stabilityColor(rank: rank).opacity(0.16)))
                            .foregroundStyle(PulsePalette.stabilityColor(rank: rank))
                    }
                    Text("30 日 Median/MAD · \(stability.latestSample?.sampleCount ?? 0) 条样本")
                        .font(.caption2)
                        .foregroundStyle(PulsePalette.tertiaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider().frame(height: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text("历史极值幅度")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                    Text(stability.amplitudeText)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(PulsePalette.primaryText)
                    HStack(spacing: 4) {
                        Text("旧版等级 \(PulseFormat.int(dataset.latest?.legacyDecayStabilityGrade))")
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.tertiaryText)
                        if stability.thermalLockedIn {
                            PulseStatusPill(text: "低温极值", tint: PulsePalette.ice, symbol: "snowflake")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Chart {
                BarMark(
                    x: .value("轨道", "真实波动"),
                    y: .value("得分", score ?? 0)
                )
                .foregroundStyle(PulsePalette.emerald.gradient)
                .cornerRadius(6)

                BarMark(
                    x: .value("轨道", "极值幅度占比"),
                    y: .value("得分", amplitudeRatioPercent)
                )
                .foregroundStyle(PulsePalette.ice.gradient)
                .cornerRadius(6)

                RuleMark(y: .value("S 级阈值", 92))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(PulsePalette.secondaryText)
                    .annotation(position: .top, alignment: .trailing) {
                        Text("S ≥ 92")
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
            }
            .chartYScale(domain: 0...100)
            .frame(height: 108)
            .chartXAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
            .chartYAxis { AxisMarks(values: [0, 50, 100]) { AxisValueLabel().font(.caption2) } }

            HStack {
                Text(stability.thermalLockedIn ? "已有记录被低温触发极值刷新，查看溯源说明" : "暂无低温触发的极值刷新记录")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.secondaryText)
                Spacer()
                Button("查看溯源") { activeSheet = .thermal }
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        }
    }

    private var amplitudeRatioPercent: Double {
        guard let amplitude = dataset.stability.historicalAmplitude, amplitude > 0 else { return 0 }
        return min(100, Double(amplitude) / 22.79)
    }

    // MARK: - C-04 电芯电化学网格

    private var cellMetricsCard: some View {
        let latest = dataset.latest
        let metrics: [(String, String, String?, String?)] = [
            ("AppleRawMax", PulseFormat.number(Double(latest?.appleRawMaxCapacity ?? 0), digits: 0), "mAh", "原始最大容量"),
            ("QmaxCell0", PulseFormat.int(latest?.qmaxCell0), "mAh", "首节电芯 Qmax"),
            ("Qmax 离散", PulseFormat.int(latest?.legacyQmaxDispersion), "mAh", qmaxRatioText),
            ("最低温", PulseFormat.number(latest?.minimumTemperatureC, digits: 1), "°C", "历史最低"),
            ("平均温", PulseFormat.number(latest?.averageTemperatureC, digits: 1), "°C", "日均"),
            ("最高温", PulseFormat.number(latest?.maximumTemperatureC, digits: 1), "°C", "历史最高"),
            ("充电电流峰值", PulseFormat.int(latest?.maximumChargeCurrentMA), "mA", "最大值"),
            ("放电电流峰值", PulseFormat.int(latest?.maximumDischargeCurrentMA), "mA", "已取绝对值"),
            ("最高组电压", PulseFormat.int(latest?.maximumPackVoltageMV), "mV", nil),
            ("最低组电压", PulseFormat.int(latest?.minimumPackVoltageMV), "mV", nil),
            ("Daily SOC", "\(PulseFormat.number(latest?.dailyMinSoc, digits: 0))–\(PulseFormat.number(latest?.dailyMaxSoc, digits: 0))", "%", "当日区间"),
            ("累计运行", PulseFormat.number(latest?.totalOperatingTimeHours, digits: 0), "h", "TotalOperatingTime")
        ]
        return PulseCard("电芯电化学指标", subtitle: "batteryxxdata 26 项展开", accent: PulsePalette.indigo) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                ForEach(metrics, id: \.0) { metric in
                    PulseInset {
                        PulseMetric(label: metric.0, value: metric.1, unit: metric.2, caption: metric.3)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("服务状态")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                    Spacer()
                    Text(latest?.serviceFlagsDescription ?? "—")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(PulsePalette.primaryText)
                }
                HStack {
                    Text("原装电池标记")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                    Spacer()
                    Text(batteryOriginText(latest))
                        .font(.caption)
                        .foregroundStyle(PulsePalette.primaryText)
                }
                HStack {
                    Text("DOFU")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                    Spacer()
                    Text(PulseFormat.date(latest?.dofuTimestamp))
                        .font(.caption)
                        .foregroundStyle(PulsePalette.primaryText)
                }
            }
            .padding(.top, 2)
        }
    }

    private var qmaxRatioText: String? {
        guard let ratio = dataset.latest?.qmaxDispersionRatio else { return nil }
        return String(format: "归一化 %.2f%%", ratio * 100)
    }

    private func batteryOriginText(_ record: BatteryRecord?) -> String {
        guard let record else { return "—" }
        if record.batterySerialChanged == 1 { return "电池序列号已变更" }
        switch record.originalBatteryStatus {
        case 0: return "样本标记 0（未知/未更换）"
        default: return "状态码 \(record.originalBatteryStatus ?? -1)"
        }
    }

    // MARK: - C-05 手动重置基线对比

    private var baselineCard: some View {
        let baseline = baselines.first
        return PulseCard("观察基线", subtitle: "手动重置后的区间对比", accent: PulsePalette.amber) {
            if let baseline {
                Chart {
                    RuleMark(y: .value("起点", baseline.overviewStartHealth))
                        .foregroundStyle(PulsePalette.secondaryText)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    RuleMark(y: .value("终点", baseline.overviewEndHealth))
                        .foregroundStyle(PulsePalette.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    PointMark(x: .value("日期", baseline.overviewStartDate), y: .value("健康度", baseline.overviewStartHealth))
                        .foregroundStyle(PulsePalette.secondaryText)
                    PointMark(x: .value("日期", baseline.overviewEndDate), y: .value("健康度", baseline.overviewEndHealth))
                        .foregroundStyle(PulsePalette.emerald)
                }
                .chartYScale(domain: baselineYDomain(baseline))
                .frame(height: 100)

                HStack(spacing: 8) {
                    PulseStatusPill(text: "起点 \(PulseFormat.percent(baseline.overviewStartHealth, digits: 2))", tint: PulsePalette.secondaryText)
                    PulseStatusPill(text: "终点 \(PulseFormat.percent(baseline.overviewEndHealth, digits: 2))", tint: PulsePalette.emerald)
                    PulseStatusPill(text: PulseFormat.signed(baseline.healthDelta, digits: 2, suffix: "%"), tint: baseline.healthDelta >= 0 ? PulsePalette.emerald : PulsePalette.coral)
                }
                HStack {
                    Text("\(baseline.overviewFileCount) 份文件 · 基线设置于 \(PulseFormat.date(baseline.resetAt))")
                        .font(.caption2)
                        .foregroundStyle(PulsePalette.tertiaryText)
                    Spacer()
                    if let percentile = baseline.overviewPercentile {
                        PulseStatusPill(text: "分位 \(PulseFormat.number(percentile, digits: 1))", tint: PulsePalette.indigo)
                    }
                }
            } else {
                PulseEmptyState(
                    symbol: "flag.checkered",
                    title: "尚未设定观察基线",
                    message: "以当前最新记录为起点，追踪后续健康度变化。",
                    actionTitle: "以当前记录设为基线",
                    action: createBaseline
                )
            }
        }
    }

    private func baselineYDomain(_ baseline: ManualResetBaseline) -> ClosedRange<Double> {
        let lower = min(baseline.overviewStartHealth, baseline.overviewEndHealth) - 3
        let upper = max(baseline.overviewStartHealth, baseline.overviewEndHealth) + 3
        return lower...upper
    }

    private func createBaseline() {
        let sorted = dataset.records
        guard let first = sorted.first, let last = sorted.last,
              let startHealth = first.resolvedHealthPercentage,
              let endHealth = last.resolvedHealthPercentage else {
            appState.showToast("当前设备还没有可用健康度数据")
            return
        }
        let baseline = ManualResetBaseline(
            resetAt: Date(),
            modelName: last.deviceModelName,
            startDate: first.analysisDate,
            endDate: last.analysisDate,
            fileCount: sorted.count,
            startHealth: startHealth,
            endHealth: endHealth
        )
        context.insert(baseline)
        try? context.save()
        appState.showToast("已创建观察基线")
    }

    // MARK: - 最近一次续航摘要

    private var enduranceSummaryCard: some View {
        PulseCard("最近一次续航", subtitle: "来自 endurance_analysis / watch_endurance_analysis", accent: PulsePalette.cyan) {
            if appState.selectedDevice == .watch {
                if let watch = latestWatchEndurance {
                    HStack(spacing: 10) {
                        PulseMetric(label: "离电时长", value: PulseFormat.duration(watch.unpluggedDurationSeconds), caption: PulseFormat.date(watch.analysisDate))
                        PulseMetric(label: "亮屏", value: PulseFormat.duration(watch.screenOnSeconds), caption: "\(PulseFormat.int(watch.screenOnCount)) 次")
                        PulseMetric(label: "磁吸功率", value: PulseFormat.watt(watch.estimatedRectifierPowerW), caption: "\(PulseFormat.int(watch.magneticChargingSampleCount)) 样本")
                    }
                } else {
                    PulseEmptyState(symbol: "applewatch", title: "暂无 Watch 续航数据", message: "导入含 watch_endurance_analysis 的旧库后自动展示。")
                }
            } else if let phone = latestPhoneEndurance {
                HStack(spacing: 10) {
                    PulseMetric(label: "续航评分", value: PulseFormat.int(phone.score), unit: phone.grade, caption: PulseFormat.date(phone.analysisDate))
                    PulseMetric(label: "亮屏未充", value: PulseFormat.hours(phone.screenOnUnpluggedHours), caption: phone.screenOnDisplayText)
                    PulseMetric(label: "拔插次数", value: PulseFormat.int(phone.unpluggedCount), caption: PulseFormat.duration(phone.unpluggedTotalDurationSeconds))
                }
                if let summary = phone.reasonSummary, !summary.isEmpty {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                        .lineLimit(2)
                }
            } else {
                PulseEmptyState(symbol: "bolt.slash", title: "暂无续航分析", message: "导入含 endurance_analysis 的旧库后自动展示。")
            }
        }
    }
}

enum OverviewSheet: String, Identifiable {
    case thermal
    case gap

    var id: String { rawValue }
}
