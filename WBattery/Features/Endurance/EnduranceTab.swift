import SwiftUI
import SwiftData
import Charts
import WBatteryShared

struct EnduranceTab: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \PhoneEnduranceRecord.analysisDate, order: .reverse) private var phoneRecords: [PhoneEnduranceRecord]
    @Query(sort: \WatchEnduranceRecord.analysisDate, order: .reverse) private var watchRecords: [WatchEnduranceRecord]
    @Query(sort: \ScreenOnEnduranceRecord.analysisDate, order: .reverse) private var screenOnRecords: [ScreenOnEnduranceRecord]

    private var latestPhone: PhoneEnduranceRecord? { phoneRecords.first }
    private var latestWatch: WatchEnduranceRecord? { watchRecords.first }

    var body: some View {
        @Bindable var appState = appState
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        PulseDeviceSwitcher(selection: $appState.selectedDevice)
                        Spacer()
                        PulseStatusPill(
                            text: appState.selectedDevice == .iphone ? "\(phoneRecords.count) 天" : "\(watchRecords.count) 天",
                            tint: PulsePalette.secondaryText,
                            symbol: "calendar"
                        )
                    }

                    if appState.selectedDevice == .iphone {
                        phoneContent
                    } else {
                        watchContent
                    }

                    PulseCard("更多分析", subtitle: "充电功率与系统卡顿", accent: PulsePalette.secondaryText) {
                        VStack(spacing: 8) {
                            NavigationLink {
                                ChargePowerView()
                            } label: {
                                navigationRow(
                                    symbol: "bolt.badge.clock",
                                    title: "充电功率会话",
                                    subtitle: "峰值功率、平滑曲线与置信度",
                                    tint: PulsePalette.amber
                                )
                            }
                            .buttonStyle(.plain)

                            NavigationLink {
                                HangTraceView()
                            } label: {
                                navigationRow(
                                    symbol: "waveform.path.ecg",
                                    title: "系统卡顿追踪",
                                    subtitle: "hang_data_file / hang_data 统计",
                                    tint: PulsePalette.coral
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("续航")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func navigationRow(symbol: String, title: String, subtitle: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PulsePalette.primaryText)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.secondaryText)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(PulsePalette.tertiaryText)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(PulsePalette.insetBackground))
        .contentShape(Rectangle())
    }

    // MARK: - iPhone 内容

    @ViewBuilder
    private var phoneContent: some View {
        if let record = latestPhone {
            scoreCard(record)
            usageBreakdownCard(record)
            screenOnTrendCard
            powerIndexCard(record)
            networkChargingCard(record)
            categoryCard
        } else {
            PulseCard("暂无 iPhone 续航分析", subtitle: "endurance_analysis 为空", accent: PulsePalette.amber) {
                PulseEmptyState(
                    symbol: "bolt.slash",
                    title: "还没有续航评分",
                    message: "导入包含 endurance_analysis 的旧库，或解析含续航事件的 Analytics 日报。"
                )
            }
        }
    }

    // MARK: - C-11 续航评分与原因拆解

    private func scoreCard(_ record: PhoneEnduranceRecord) -> some View {
        let score = record.score ?? 0
        let items = record.reasonItems
        return PulseCard("续航综合评分", subtitle: record.briefDescription ?? "来自 endurance_analysis", accent: scoreColor(score)) {
            HStack(alignment: .center, spacing: 16) {
                Chart {
                    SectorMark(
                        angle: .value("评分", Double(score)),
                        innerRadius: .ratio(0.7),
                        angularInset: 3
                    )
                    .cornerRadius(8)
                    .foregroundStyle(scoreColor(score))
                    SectorMark(
                        angle: .value("差距", Double(max(0, 100 - score))),
                        innerRadius: .ratio(0.7)
                    )
                    .foregroundStyle(PulsePalette.insetBackground)
                }
                .frame(width: 132, height: 132)
                .chartLegend(.hidden)
                .overlay {
                    VStack(spacing: 2) {
                        Text("\(score)")
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(PulsePalette.primaryText)
                        Text(record.grade ?? "—")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(scoreColor(score))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(record.reasonSummary ?? "暂无摘要")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        PulseStatusPill(text: PulseFormat.date(record.analysisDate), tint: PulsePalette.secondaryText, symbol: "calendar")
                        if record.hasSlowCharging {
                            PulseStatusPill(text: "慢充", tint: PulsePalette.amber, symbol: "tortoise")
                        }
                    }
                }
            }

            if !items.isEmpty {
                Chart {
                    ForEach(items) { item in
                        BarMark(
                            x: .value("影响", item.delta),
                            y: .value("原因", item.title)
                        )
                        .foregroundStyle(item.delta >= 0 ? PulsePalette.emerald : PulsePalette.coral)
                        .cornerRadius(5)
                    }
                }
                .chartXAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                .chartYAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                .frame(height: CGFloat(items.count) * 30 + 16)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(items) { item in
                        HStack(alignment: .top, spacing: 6) {
                            Text(PulseFormat.signed(item.delta, digits: 0))
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .foregroundStyle(item.delta >= 0 ? PulsePalette.emerald : PulsePalette.coral)
                                .frame(width: 30, alignment: .leading)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(PulsePalette.primaryText)
                                Text(item.detail)
                                    .font(.caption2)
                                    .foregroundStyle(PulsePalette.secondaryText)
                            }
                        }
                    }
                }
            }
        }
    }

    private func scoreColor(_ score: Int) -> Color {
        switch score {
        case 85...: return PulsePalette.emerald
        case 70..<85: return PulsePalette.cyan
        case 55..<70: return PulsePalette.amber
        default: return PulsePalette.coral
        }
    }

    // MARK: - C-12 24 小时状态时长分解

    private func usageBreakdownCard(_ record: PhoneEnduranceRecord) -> some View {
        let segments = usageSegments(record)
        let total = segments.reduce(0) { $0 + $1.value }
        return PulseCard("24 小时使用结构", subtitle: "总时长 \(PulseFormat.hours(record.totalDurationHours))", accent: PulsePalette.indigo) {
            if total <= 0 {
                PulseEmptyState(symbol: "clock", title: "暂无时长分解", message: "该记录没有 24 小时分段数据。")
            } else {
                Chart {
                    ForEach(segments) { segment in
                        SectorMark(
                            angle: .value("小时", segment.value),
                            innerRadius: .ratio(0.55),
                            angularInset: 2
                        )
                        .cornerRadius(4)
                        .foregroundStyle(segment.tint)
                    }
                }
                .frame(height: 190)
                .chartLegend(.hidden)

                VStack(spacing: 6) {
                    ForEach(segments) { segment in
                        HStack(spacing: 8) {
                            Circle().fill(segment.tint).frame(width: 8, height: 8)
                            Text(segment.name)
                                .font(.caption)
                                .foregroundStyle(PulsePalette.secondaryText)
                            Spacer()
                            Text(String(format: "%.2f h", segment.value))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(PulsePalette.primaryText)
                            Text(String(format: "%.0f%%", segment.value / total * 100))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(PulsePalette.tertiaryText)
                                .frame(width: 36, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }

    private func usageSegments(_ record: PhoneEnduranceRecord) -> [NamedValue] {
        [
            NamedValue(name: "亮屏未充", value: record.screenOnUnpluggedHours ?? 0, tint: PulsePalette.cyan),
            NamedValue(name: "亮屏充电", value: record.screenOnChargingHours ?? 0, tint: PulsePalette.emerald),
            NamedValue(name: "待机未充", value: record.standbyUnpluggedHours ?? 0, tint: PulsePalette.indigo),
            NamedValue(name: "后台未充", value: record.backgroundUnpluggedHours ?? 0, tint: PulsePalette.amber),
            NamedValue(name: "深度待机", value: record.deepStandbyUnpluggedHours ?? 0, tint: PulsePalette.ice),
            NamedValue(name: "息屏充电", value: record.screenOffChargingHours ?? 0, tint: PulsePalette.emerald.opacity(0.7)),
            NamedValue(name: "插电空闲", value: record.pluggedIdleHours ?? 0, tint: PulsePalette.secondaryText.opacity(0.7))
        ].filter { $0.value > 0 }
    }

    // MARK: - C-13 亮屏续航趋势

    private var screenOnTrendCard: some View {
        let sorted = screenOnRecords.sorted { $0.analysisDate < $1.analysisDate }.suffix(30)
        return PulseCard("亮屏续航趋势", subtitle: "bt_xuhang · 近 30 天", accent: PulsePalette.cyan) {
            if sorted.isEmpty {
                PulseEmptyState(symbol: "sun.max", title: "暂无亮屏记录", message: "导入 bt_xuhang 表后展示每日亮屏时长。")
            } else {
                Chart {
                    ForEach(Array(sorted)) { record in
                        BarMark(
                            x: .value("日期", record.analysisDate),
                            y: .value("小时", record.screenOnUnpluggedHours)
                        )
                        .foregroundStyle(PulsePalette.cyan.gradient)
                        .cornerRadius(3)
                    }
                    ForEach(Array(sorted)) { record in
                        if let charging = record.screenOnChargingHours {
                            BarMark(
                                x: .value("日期", record.analysisDate),
                                y: .value("小时", charging)
                            )
                            .foregroundStyle(PulsePalette.emerald.gradient)
                            .cornerRadius(3)
                        }
                    }
                    ForEach(movingAverage(Array(sorted)), id: \.date) { point in
                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("7 日均值", point.value)
                        )
                        .foregroundStyle(PulsePalette.amber)
                        .lineStyle(StrokeStyle(lineWidth: 1.8))
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel().font(.caption2) } }
                .frame(height: 200)

                HStack(spacing: 10) {
                    legendDot(color: PulsePalette.cyan, text: "亮屏未充")
                    legendDot(color: PulsePalette.emerald, text: "亮屏充电")
                    legendDot(color: PulsePalette.amber, text: "7 日均值")
                }

                if let note = sorted.compactMap({ $0.summaryNotes }).last, !note.isEmpty {
                    Text("高耗电提示：\(note)")
                        .font(.caption2)
                        .foregroundStyle(PulsePalette.secondaryText)
                }
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.caption2).foregroundStyle(PulsePalette.secondaryText)
        }
    }

    private func movingAverage(_ records: [ScreenOnEnduranceRecord]) -> [DatedValue] {
        guard records.count >= 3 else { return [] }
        var output: [DatedValue] = []
        for index in records.indices {
            let start = max(0, index - 6)
            let window = records[start...index]
            let average = window.map { $0.screenOnUnpluggedHours }.reduce(0, +) / Double(window.count)
            output.append(DatedValue(date: records[index].analysisDate, value: average))
        }
        return output
    }

    // MARK: - C-14 7 维功耗指数

    private func powerIndexCard(_ record: PhoneEnduranceRecord) -> some View {
        let items: [NamedValue] = [
            NamedValue(name: "亮屏未充", value: record.screenOnUnpluggedPowerIndex ?? 0, tint: PulsePalette.cyan),
            NamedValue(name: "待机", value: record.standbyPowerIndex ?? 0, tint: PulsePalette.indigo),
            NamedValue(name: "后台", value: record.backgroundPowerIndex ?? 0, tint: PulsePalette.amber),
            NamedValue(name: "深度待机", value: record.deepStandbyPowerIndex ?? 0, tint: PulsePalette.ice),
            NamedValue(name: "息屏充电", value: record.screenOffChargingPowerIndex ?? 0, tint: PulsePalette.emerald),
            NamedValue(name: "亮屏充电", value: record.screenOnChargingPowerIndex ?? 0, tint: PulsePalette.emerald.opacity(0.7)),
            NamedValue(name: "插电空闲", value: record.pluggedIdlePowerIndex ?? 0, tint: PulsePalette.secondaryText)
        ].filter { $0.value > 0 }.sorted { $0.value > $1.value }

        return PulseCard("7 维功耗指数", subtitle: "数值越低越省电", accent: PulsePalette.amber) {
            if items.isEmpty {
                PulseEmptyState(symbol: "chart.bar", title: "暂无功耗指数", message: "该记录缺少 power_index 字段。")
            } else {
                Chart {
                    ForEach(items) { item in
                        BarMark(
                            x: .value("指数", item.value),
                            y: .value("场景", item.name)
                        )
                        .foregroundStyle(item.tint.gradient)
                        .cornerRadius(5)
                        .annotation(position: .trailing) {
                            Text(String(format: "%.2f", item.value))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(PulsePalette.secondaryText)
                        }
                    }
                }
                .chartXAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                .chartYAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                .frame(height: CGFloat(items.count) * 34 + 12)
            }
        }
    }

    // MARK: - C-15 网络、充电策略与行为

    private func networkChargingCard(_ record: PhoneEnduranceRecord) -> some View {
        let network = [
            NamedValue(name: "Wi-Fi", value: record.wifiPrimarySeconds ?? 0, tint: PulsePalette.emerald),
            NamedValue(name: "蜂窝", value: record.cellularPrimarySeconds ?? 0, tint: PulsePalette.cyan),
            NamedValue(name: "未知", value: record.unknownPrimarySeconds ?? 0, tint: PulsePalette.secondaryText)
        ].filter { $0.value > 0 }

        return PulseCard("网络、充电策略与行为", accent: PulsePalette.indigo) {
            if !network.isEmpty {
                Chart {
                    ForEach(network) { item in
                        BarMark(
                            x: .value("占比", item.value),
                            y: .value("网络", "网络")
                        )
                        .foregroundStyle(by: .value("类型", item.name))
                        .cornerRadius(4)
                    }
                }
                .chartForegroundStyleScale([
                    "Wi-Fi": PulsePalette.emerald,
                    "蜂窝": PulsePalette.cyan,
                    "未知": PulsePalette.secondaryText
                ])
                .chartLegend(position: .bottom, spacing: 8)
                .chartYAxis(.hidden)
                .frame(height: 64)
            }

            VStack(spacing: 8) {
                metricRow("蓝牙连接", PulseFormat.hours(record.bluetoothConnectedHours))
                metricRow("低电量模式", "\(PulseFormat.hours(record.lowPowerOnHours)) · 切换 \(PulseFormat.int(record.lowPowerToggleCount)) 次")
                metricRow("优化充电", record.optimizedChargingEnabled ? "已启用 · 介入 \(PulseFormat.int(record.optimizedChargingEngagedCount)) 次" : "未启用")
                metricRow("智能充电", record.smartChargingEnabled ? (record.smartChargingChargeLimited ? "已启用 · 已限充" : "已启用") : "未启用")
                metricRow("无线充电", "亮屏 \(PulseFormat.hours(fromSeconds: record.wirelessScreenOnSeconds)) · 息屏 \(PulseFormat.hours(fromSeconds: record.wirelessScreenOffSeconds))")
                metricRow("拔插", "\(PulseFormat.int(record.unpluggedCount)) 次 · \(PulseFormat.duration(record.unpluggedTotalDurationSeconds))")
                metricRow("充/放电能量", "\(PulseFormat.number(record.totalChargeInEnergy, digits: 1)) / \(PulseFormat.number(record.totalDischargeEnergy, digits: 1))")
                metricRow("后台唤醒", "\(PulseFormat.int(record.backgroundWakeEventCount)) 次")
                metricRow("亮屏切换", "\(PulseFormat.int(record.screenOnStateChangeCount)) 次")
                if record.hasSlowCharging {
                    metricRow("慢充原因码", PulseFormat.int(record.slowChargingReasonCode), tint: PulsePalette.amber)
                }
            }
        }
    }

    private func metricRow(_ label: String, _ value: String, tint: Color = PulsePalette.primaryText) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
            Spacer(minLength: 12)
            Text(value)
                .font(.caption.monospacedDigit())
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: - C-16 应用分类能耗

    private var categoryCard: some View {
        let records = phoneRecords.prefix(30)
        var counts: [String: Int] = [:]
        var engagement: Set<String> = []
        for record in records {
            for category in record.topCategories { counts[category, default: 0] += 1 }
            for category in record.highEngagementCategories { engagement.insert(category) }
        }
        let sorted = counts.sorted { $0.value > $1.value }

        return PulseCard("应用分类能耗", subtitle: "近 30 天高耗电分类频次", accent: PulsePalette.coral) {
            if sorted.isEmpty && engagement.isEmpty {
                PulseEmptyState(symbol: "square.grid.2x2", title: "暂无分类数据", message: "该数据集没有 top_category / high_engagement_category 字段。")
            } else {
                if !sorted.isEmpty {
                    Chart {
                        ForEach(sorted, id: \.key) { item in
                            BarMark(
                                x: .value("出现天数", item.value),
                                y: .value("分类", item.key)
                            )
                            .foregroundStyle(PulsePalette.coral.gradient)
                            .cornerRadius(4)
                        }
                    }
                    .chartXAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                    .chartYAxis { AxisMarks { AxisValueLabel().font(.caption2) } }
                    .frame(height: CGFloat(sorted.count) * 30 + 16)
                }

                if !engagement.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(Array(engagement).sorted(), id: \.self) { category in
                            PulseStatusPill(text: category, tint: PulsePalette.indigo, symbol: "flame")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Watch 内容

    @ViewBuilder
    private var watchContent: some View {
        if let record = latestWatch {
            watchActiveCard(record)
            watchChargingCard(record)
        } else {
            PulseCard("暂无 Apple Watch 续航分析", subtitle: "watch_endurance_analysis 为空", accent: PulsePalette.indigo) {
                PulseEmptyState(
                    symbol: "applewatch",
                    title: "还没有手表续航数据",
                    message: "导入包含 watch_endurance_analysis 的旧库；原生 .ips 的 96 段细粒度解析为增强项。"
                )
            }
        }
    }

    // MARK: - C-17 Watch 全天活跃 96 段

    private func watchActiveCard(_ record: WatchEnduranceRecord) -> some View {
        let payload = record.decodedPayload
        let segments = payload?.activeDurations?.segments ?? []
        let topIndices = Set((payload?.activeDurations?.topSegments ?? []).map { $0.index })
        return PulseCard("全天活跃 96 段", subtitle: "15 分钟粒度 · \(segments.count) 段", accent: PulsePalette.indigo) {
            HStack(spacing: 10) {
                PulseMetric(label: "离电时长", value: PulseFormat.duration(record.unpluggedDurationSeconds))
                PulseMetric(label: "亮屏时长", value: PulseFormat.duration(record.screenOnSeconds), caption: "\(PulseFormat.int(record.screenOnCount)) 次")
                PulseMetric(label: "手腕活跃", value: PulseFormat.duration(record.wristActiveSeconds))
            }
            HStack(spacing: 10) {
                PulseMetric(label: "后台唤醒", value: PulseFormat.duration(record.backgroundWakeSeconds))
                PulseMetric(label: "深度待机", value: PulseFormat.duration(record.deepStandbySeconds))
                PulseMetric(label: "蓝牙连接", value: PulseFormat.duration(record.bluetoothConnectedSeconds))
            }

            if segments.isEmpty {
                PulseEmptyState(symbol: "chart.bar.xaxis", title: "该记录没有 96 段明细", message: "旧库 payload_json 缺失时降级展示总时长卡片。")
            } else {
                Chart {
                    ForEach(segments) { segment in
                        BarMark(
                            x: .value("时段", segment.index),
                            y: .value("亮屏秒", segment.screenOnSeconds ?? 0)
                        )
                        .foregroundStyle(topIndices.contains(segment.index) ? PulsePalette.cyan : PulsePalette.cyan.opacity(0.55))
                        BarMark(
                            x: .value("时段", segment.index),
                            y: .value("唤醒秒", segment.wakeSeconds ?? 0)
                        )
                        .foregroundStyle(PulsePalette.indigo.opacity(0.7))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: [0, 16, 32, 48, 64, 80, 95]) { value in
                        AxisValueLabel {
                            if let index = value.as(Int.self) {
                                Text(String(format: "%02d:00", index / 4))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                .frame(height: 190)

                HStack(spacing: 10) {
                    legendDot(color: PulsePalette.cyan, text: "亮屏秒数")
                    legendDot(color: PulsePalette.indigo, text: "唤醒秒数")
                    Spacer()
                    Text("高亮 = 活跃峰值段")
                        .font(.caption2)
                        .foregroundStyle(PulsePalette.tertiaryText)
                }
            }
        }
    }

    // MARK: - C-18 Watch 充电与磁吸功率

    private func watchChargingCard(_ record: WatchEnduranceRecord) -> some View {
        let payload = record.decodedPayload
        let chargingSegments = payload?.charging?.segments ?? []
        let sessions = payload?.charging?.sessions ?? []

        return PulseCard("充电与磁吸功率", subtitle: "电量曲线与充电时段", accent: PulsePalette.emerald) {
            HStack(spacing: 10) {
                PulseMetric(
                    label: "磁吸平均电压",
                    value: PulseFormat.number(record.avgRectifierVoltageV, digits: 2),
                    unit: "V",
                    caption: "整流输出"
                )
                PulseMetric(
                    label: "平均电流",
                    value: PulseFormat.number(record.avgRectifierCurrentMA, digits: 0),
                    unit: "mA",
                    caption: "\(PulseFormat.int(record.magneticChargingSampleCount)) 样本"
                )
                PulseMetric(
                    label: "估算功率",
                    value: PulseFormat.number(record.estimatedRectifierPowerW, digits: 2),
                    unit: "W",
                    tint: PulsePalette.emerald
                )
            }

            if chargingSegments.isEmpty {
                PulseEmptyState(symbol: "bolt", title: "该记录没有充电分段", message: "仅展示磁吸充电汇总指标。")
            } else {
                Chart {
                    ForEach(chargingSegments) { segment in
                        if segment.isChargingNow {
                            RectangleMark(
                                xStart: .value("开始", Double(segment.index) - 0.5),
                                xEnd: .value("结束", Double(segment.index) + 0.5),
                                yStart: .value("低", 0),
                                yEnd: .value("高", 100)
                            )
                            .foregroundStyle(PulsePalette.emerald.opacity(0.12))
                        }
                        if let level = segment.batteryLevel {
                            LineMark(
                                x: .value("时段", Double(segment.index)),
                                y: .value("电量", level)
                            )
                            .foregroundStyle(PulsePalette.emerald)
                            .lineStyle(StrokeStyle(lineWidth: 1.6))
                        }
                    }
                }
                .chartYScale(domain: 0...100)
                .chartXAxis {
                    AxisMarks(values: [0, 24, 48, 72, 95]) { value in
                        AxisValueLabel {
                            if let index = value.as(Double.self) {
                                Text(String(format: "%02d:00", Int(index) / 4))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                .frame(height: 190)

                if !sessions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("充电会话")
                            .font(.caption)
                            .foregroundStyle(PulsePalette.secondaryText)
                        ForEach(sessions) { session in
                            HStack {
                                Text("\(session.startTimeLabel ?? "—") → \(session.endTimeLabel ?? "—")")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(PulsePalette.primaryText)
                                Spacer()
                                Text("\(PulseFormat.number(session.startBatteryLevel, digits: 0))% → \(PulseFormat.number(session.endBatteryLevel, digits: 0))%")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(PulsePalette.secondaryText)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// 简易流式布局（胶囊标签云）。
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
