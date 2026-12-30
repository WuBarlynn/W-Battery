import SwiftUI
import SwiftData
import Charts
import WBatteryShared

struct TrendsTab: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \BatteryRecord.analysisDate, order: .reverse) private var records: [BatteryRecord]
    @Query private var snapshots: [HealthHistorySnapshot]

    @State private var chartMode: TemperatureChartMode = .temperature
    @State private var selectedDate: Date?
    @State private var showCellMetrics = false
    @State private var showThermalSheet = false

    private var dataset: DeviceDataset {
        DeviceDataset(deviceKind: appState.selectedDevice, records: records)
    }

    private var filtered: [BatteryRecord] {
        dataset.filtered(range: appState.trendRange)
    }

    private var stabilitySamples: [DailyStabilitySample] {
        guard let first = filtered.first?.analysisDate else { return [] }
        return dataset.stability.dailySamples.filter { $0.date >= first }
    }

    private var capacityDomain: ClosedRange<Double> {
        let values = filtered.flatMap { record -> [Double] in
            [
                record.nominalChargeCapacity,
                record.effectiveDesignCapacity,
                showCellMetrics ? record.appleRawMaxCapacity.map(Double.init) : nil,
                showCellMetrics ? record.qmaxCell0.map(Double.init) : nil
            ].compactMap { $0 }
        }
        guard let minimum = values.min(), let maximum = values.max() else {
            return 3000...4600
        }
        let span = max(maximum - minimum, 80)
        let padding = max(24, span * 0.14)
        return (minimum - padding)...(maximum + padding)
    }

    private var capacitySubtitle: String {
        guard let latest = filtered.last else {
            return "NCC / AppleRawMax / Qmax 与设计容量参考线"
        }
        let model = latest.deviceModelName ?? latest.deviceKind.displayName
        if let design = latest.effectiveDesignCapacity {
            return "\(model) · 设计容量 \(PulseFormat.number(design, digits: 0)) mAh"
        }
        return "\(model) · 设计容量待补全"
    }

    private var selectedRecord: BatteryRecord? {
        guard let selectedDate else { return nil }
        return filtered.min {
            abs($0.analysisDate.timeIntervalSince(selectedDate)) < abs($1.analysisDate.timeIntervalSince(selectedDate))
        }
    }

    var body: some View {
        @Bindable var appState = appState
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        PulseDeviceSwitcher(selection: $appState.selectedDevice)
                        Spacer()
                        PulseStatusPill(text: "\(filtered.count) 条", tint: PulsePalette.secondaryText, symbol: "chart.bar.doc.horizontal")
                    }
                    PulseRangePicker(selection: $appState.trendRange)

                    if filtered.isEmpty {
                        PulseCard("暂无趋势数据", accent: PulsePalette.amber) {
                            PulseEmptyState(symbol: "chart.xyaxis.line", title: "还没有可绘制的记录", message: "导入数据后即可查看真实容量、双轨稳定性与温度趋势。")
                        }
                    } else {
                        capacityTrendCard
                        stabilityTrendCard
                        temperatureCyclesCard
                        degradationCard
                        snapshotCard
                        recordListCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("趋势")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showThermalSheet) {
                ThermalAnomalySheet(
                    deviceKind: appState.selectedDevice,
                    anomalies: dataset.stability.anomalies,
                    points: dataset.points
                )
            }
        }
    }

    // MARK: - C-06 容量与健康度多轨趋势

    /// 7 点滑动均值：抑制单日 FCC 抖动造成的锯齿，趋势更易读。
    private var smoothedNCCSeries: [DatedValue] {
        let points = filtered.compactMap { record -> DatedValue? in
            guard let ncc = record.nominalChargeCapacity else { return nil }
            return DatedValue(date: record.analysisDate, value: ncc)
        }
        guard points.count > 3 else { return points }
        let halfWindow = 3
        return points.indices.map { index in
            let start = max(0, index - halfWindow)
            let end = min(points.count - 1, index + halfWindow)
            let slice = points[start...end]
            let average = slice.reduce(0.0) { $0 + $1.value } / Double(slice.count)
            return DatedValue(date: points[index].date, value: average)
        }
    }

    private var xAxisDates: [Date] {
        guard let first = filtered.first?.analysisDate, let last = filtered.last?.analysisDate else { return [] }
        let span = last.timeIntervalSince(first)
        guard span > 0 else { return [first] }
        return [first, first.addingTimeInterval(span / 3), first.addingTimeInterval(span * 2 / 3)]
    }

    private var capacityTrendCard: some View {
        PulseCard("容量与健康度", subtitle: capacitySubtitle, accent: PulsePalette.cyan) {
            Chart {
                ForEach(smoothedNCCSeries) { point in
                    AreaMark(
                        x: .value("日期", point.date),
                        y: .value("容量", point.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [PulsePalette.cyan.opacity(0.14), PulsePalette.cyan.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("日期", point.date),
                        y: .value("容量", point.value),
                        series: .value("系列", "NCC 均值")
                    )
                    .foregroundStyle(PulsePalette.cyan)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                }

                ForEach(filtered) { record in
                    if let ncc = record.nominalChargeCapacity {
                        PointMark(
                            x: .value("日期", record.analysisDate),
                            y: .value("容量", ncc)
                        )
                        .symbolSize(10)
                        .foregroundStyle(PulsePalette.cyan.opacity(0.28))
                    }
                    if showCellMetrics, let raw = record.appleRawMaxCapacity {
                        LineMark(
                            x: .value("日期", record.analysisDate),
                            y: .value("AppleRawMax", Double(raw)),
                            series: .value("系列", "RawMax")
                        )
                        .foregroundStyle(PulsePalette.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
                        .interpolationMethod(.monotone)
                    }
                    if showCellMetrics, let qmax = record.qmaxCell0 {
                        LineMark(
                            x: .value("日期", record.analysisDate),
                            y: .value("Qmax", Double(qmax)),
                            series: .value("系列", "Qmax")
                        )
                        .foregroundStyle(PulsePalette.indigo)
                        .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [2, 3]))
                        .interpolationMethod(.monotone)
                    }
                }

                if let design = filtered.last?.effectiveDesignCapacity {
                    RuleMark(y: .value("设计容量", design))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [6, 5]))
                        .foregroundStyle(PulsePalette.secondaryText.opacity(0.8))
                }

                if let selectedDate {
                    RuleMark(x: .value("选中", selectedDate))
                        .foregroundStyle(PulsePalette.primaryText.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYScale(domain: capacityDomain)
            .frame(height: 208)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(PulsePalette.secondaryText.opacity(0.16))
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(PulseFormat.number(number, digits: 0))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(PulsePalette.tertiaryText)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: xAxisDates) { value in
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(PulseFormat.monthDay(date))
                                .font(.caption2)
                                .foregroundStyle(PulsePalette.tertiaryText)
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                legendDot(color: PulsePalette.cyan, text: "NCC 均值")
                if showCellMetrics {
                    legendDot(color: PulsePalette.emerald, text: "RawMax")
                    legendDot(color: PulsePalette.indigo, text: "Qmax")
                }
                Spacer(minLength: 0)
                if let record = selectedRecord {
                    Text("\(PulseFormat.monthDay(record.analysisDate)) · \(PulseFormat.percent(record.resolvedHealthPercentage, digits: 1))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(PulsePalette.primaryText)
                } else if let latest = filtered.last {
                    Text(PulseFormat.percent(latest.resolvedHealthPercentage, digits: 1))
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(PulsePalette.healthColor(latest.resolvedHealthPercentage))
                }
            }

            HStack {
                Text(showCellMetrics ? "已叠加 RawMax / Qmax 电芯曲线" : "仅显示真实容量趋势，避免量程被电芯极值拉大")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.tertiaryText)
                Spacer(minLength: 8)
                Button(showCellMetrics ? "隐藏电芯曲线" : "叠加电芯曲线") {
                    withAnimation(.smooth(duration: 0.2)) { showCellMetrics.toggle() }
                }
                .font(.caption2.weight(.semibold))
                .buttonStyle(.glass)
                .controlSize(.mini)
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.caption2).foregroundStyle(PulsePalette.secondaryText)
        }
    }

    // MARK: - C-07 双轨稳定性与低温异常

    private var stabilityTrendCard: some View {
        PulseCard(
            "双轨稳定性",
            subtitle: "上：历史 FCC 极值包络　下：30 日 Median ± 2×MAD 真实波动带",
            accent: PulsePalette.ice
        ) {
            Chart {
                ForEach(filtered) { record in
                    if let minimum = record.minimumFCC, let maximum = record.maximumFCC,
                       minimum > 0, maximum > 0 {
                        AreaMark(
                            x: .value("日期", record.analysisDate),
                            yStart: .value("MinFCC", minimum),
                            yEnd: .value("MaxFCC", maximum)
                        )
                        .foregroundStyle(PulsePalette.ice.opacity(0.16))
                        .interpolationMethod(.monotone)
                    }
                }
                ForEach(dataset.stability.anomalies) { anomaly in
                    PointMark(
                        x: .value("日期", anomaly.date),
                        y: .value("MinFCC", anomaly.minimumFCC)
                    )
                    .symbolSize(64)
                    .foregroundStyle(PulsePalette.ice)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 138)
            .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
            .chartXAxis(.hidden)

            Chart {
                ForEach(stabilitySamples) { sample in
                    AreaMark(
                        x: .value("日期", sample.date),
                        yStart: .value("下界", sample.lowerBand),
                        yEnd: .value("上界", sample.upperBand)
                    )
                    .foregroundStyle(PulsePalette.emerald.opacity(0.18))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("日期", sample.date),
                        y: .value("中位数", sample.nominalMedian)
                    )
                    .foregroundStyle(PulsePalette.emerald)
                    .lineStyle(StrokeStyle(lineWidth: 1.6))
                    .interpolationMethod(.monotone)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 138)
            .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel().font(.caption2) } }

            HStack {
                Text("冰蓝点 = 低温触发的 MinimumFCC 刷新")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.secondaryText)
                Spacer()
                Button("异常溯源") { showThermalSheet = true }
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        }
    }

    // MARK: - C-08 温度极值与循环增长

    private var temperatureCyclesCard: some View {
        PulseCard("温度与循环", subtitle: "每日温度极值 / 累计循环速率", accent: PulsePalette.amber) {
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 6) {
                    ForEach(TemperatureChartMode.allCases) { mode in
                        Button {
                            withAnimation(.smooth(duration: 0.2)) { chartMode = mode }
                        } label: {
                            Text(mode.title)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .foregroundStyle(chartMode == mode ? PulsePalette.primaryText : PulsePalette.secondaryText)
                        }
                        .buttonStyle(.plain)
                        .pulseGlass(in: Capsule())
                    }
                }
            }

            if chartMode == .temperature {
                Chart {
                    ForEach(filtered) { record in
                        if let minimum = record.minimumTemperatureC, let maximum = record.maximumTemperatureC {
                            BarMark(
                                x: .value("日期", record.analysisDate),
                                yStart: .value("最低", minimum),
                                yEnd: .value("最高", maximum)
                            )
                            .foregroundStyle(PulsePalette.amber.opacity(0.35))
                            .cornerRadius(2)
                        }
                        if let average = record.averageTemperatureC {
                            PointMark(
                                x: .value("日期", record.analysisDate),
                                y: .value("平均", average)
                            )
                            .symbolSize(18)
                            .foregroundStyle(PulsePalette.coral)
                        }
                    }
                    RuleMark(y: .value("低温线", 15))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(PulsePalette.ice.opacity(0.7))
                }
                .frame(height: 190)
                .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel().font(.caption2) } }
            } else {
                Chart {
                    ForEach(filtered) { record in
                        if let cycles = record.cycleCount {
                            LineMark(
                                x: .value("日期", record.analysisDate),
                                y: .value("循环", cycles)
                            )
                            .foregroundStyle(PulsePalette.indigo)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            .interpolationMethod(.monotone)
                        }
                    }
                }
                .frame(height: 190)
                .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.caption2) } }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel().font(.caption2) } }

                if let first = filtered.first, let last = filtered.last,
                   let firstCycles = first.cycleCount, let lastCycles = last.cycleCount {
                    let days = max(Calendar.current.dateComponents([.day], from: first.analysisDate, to: last.analysisDate).day ?? 1, 1)
                    let perDay = Double(lastCycles - firstCycles) / Double(days)
                    HStack {
                        PulseStatusPill(text: "累计 \(lastCycles) 次", tint: PulsePalette.indigo, symbol: "arrow.triangle.2.circlepath")
                        PulseStatusPill(text: String(format: "日均 %.2f 次", perDay), tint: PulsePalette.secondaryText)
                    }
                }
            }
        }
    }

    // MARK: - C-09 衰减预测

    private var degradationCard: some View {
        let prediction = DegradationPredictor.predict(points: filtered.map { $0.stabilityPoint }, referenceDate: Date())
        return PulseCard("衰减与寿命预测", subtitle: "Theil-Sen 稳健斜率", accent: PulsePalette.coral) {
            if prediction.isPlateau {
                PulseEmptyState(symbol: "minus.plus.batteryblock", title: "容量平台期", message: prediction.message)
            } else {
                HStack(spacing: 10) {
                    PulseMetric(
                        label: "每 100 次循环",
                        value: PulseFormat.number(prediction.lossPer100CyclesMAh, digits: 0),
                        unit: "mAh",
                        caption: "NCC 衰减"
                    )
                    PulseMetric(
                        label: "每月衰减",
                        value: PulseFormat.number(prediction.monthlyLossPercent, digits: 2),
                        unit: "%",
                        caption: "线性外推"
                    )
                    PulseMetric(
                        label: "预计触达 80%",
                        value: PulseFormat.date(prediction.predictedDate),
                        caption: prediction.remainingCycles.map { "剩余约 \($0) 次循环" }
                    )
                }

                if let predictedDate = prediction.predictedDate, let latest = filtered.last {
                    Chart {
                        ForEach(filtered) { record in
                            if let health = record.resolvedHealthPercentage {
                                LineMark(
                                    x: .value("日期", record.analysisDate),
                                    y: .value("健康度", health)
                                )
                                .foregroundStyle(PulsePalette.cyan)
                                .interpolationMethod(.monotone)
                            }
                        }
                        RuleMark(y: .value("阈值", 80))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(PulsePalette.coral)
                            .annotation(position: .bottomLeading) {
                                Text("80%").font(.caption2).foregroundStyle(PulsePalette.coral)
                            }
                        if let health = latest.resolvedHealthPercentage {
                            LineMark(
                                x: .value("日期", latest.analysisDate),
                                y: .value("健康度", health)
                            )
                            .foregroundStyle(PulsePalette.coral.opacity(0))
                            LineMark(
                                x: .value("日期", predictedDate),
                                y: .value("健康度", 80.0)
                            )
                            .foregroundStyle(PulsePalette.coral)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        }
                    }
                    .frame(height: 190)
                    .chartYScale(domain: 65...110)
                    .chartYAxis {
                        AxisMarks(position: .leading, values: [70, 80, 90, 100, 110]) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(PulsePalette.secondaryText.opacity(0.16))
                            AxisValueLabel {
                                if let number = value.as(Double.self) {
                                    Text("\(Int(number))%")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(PulsePalette.tertiaryText)
                                }
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4)) { value in
                            AxisValueLabel {
                                if let date = value.as(Date.self) {
                                    Text(PulseFormat.monthDay(date))
                                        .font(.caption2)
                                        .foregroundStyle(PulsePalette.tertiaryText)
                                }
                            }
                        }
                    }

                    HStack {
                        Text(prediction.message)
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.secondaryText)
                        Spacer()
                        if let low = prediction.confidenceLowDate, let high = prediction.confidenceHighDate {
                            Text("\(PulseFormat.monthDay(low)) ~ \(PulseFormat.monthDay(high))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(PulsePalette.tertiaryText)
                        }
                    }
                }
            }
        }
    }

    // MARK: - C-10 历史健康度快照

    private var snapshotCard: some View {
        PulseCard("历史健康度快照", subtitle: "health_history 独立归档点", accent: PulsePalette.indigo) {
            let validSnapshots = snapshots.compactMap { snapshot -> DatedValue? in
                guard let date = snapshot.analysisDate, let health = snapshot.healthPercentage else { return nil }
                return DatedValue(date: date, value: health, label: snapshot.fileName ?? "")
            }
            .sorted { $0.date < $1.date }

            if validSnapshots.isEmpty {
                PulseEmptyState(
                    symbol: "clock.arrow.circlepath",
                    title: "暂无健康度快照",
                    message: "支持导入旧版 health_history，或随每次导入自动归档快照。"
                )
            } else {
                Chart {
                    ForEach(filtered) { record in
                        if let health = record.resolvedHealthPercentage {
                            LineMark(
                                x: .value("日期", record.analysisDate),
                                y: .value("健康度", health)
                            )
                            .foregroundStyle(PulsePalette.cyan.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1))
                            .interpolationMethod(.monotone)
                        }
                    }
                    ForEach(validSnapshots) { snapshot in
                        PointMark(
                            x: .value("日期", snapshot.date),
                            y: .value("健康度", snapshot.value)
                        )
                        .symbolSize(40)
                        .foregroundStyle(PulsePalette.indigo)
                    }
                }
                .chartYScale(domain: 60...110)
                .frame(height: 170)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [60, 80, 100]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(PulsePalette.secondaryText.opacity(0.16))
                        AxisValueLabel {
                            if let number = value.as(Double.self) {
                                Text("\(Int(number))%")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(PulsePalette.tertiaryText)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(PulseFormat.monthDay(date))
                                    .font(.caption2)
                                    .foregroundStyle(PulsePalette.tertiaryText)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 原始记录列表

    private var recordListCard: some View {
        PulseCard("原始记录明细", subtitle: "点击查看全部字段与原始 JSON", accent: PulsePalette.secondaryText) {
            VStack(spacing: 0) {
                ForEach(Array(filtered.suffix(30).reversed())) { record in
                    NavigationLink {
                        BatteryRecordDetailView(record: record)
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(PulseFormat.date(record.analysisDate))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(PulsePalette.primaryText)
                                Text(record.fileName)
                                    .font(.caption2)
                                    .foregroundStyle(PulsePalette.tertiaryText)
                                    .lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(PulseFormat.percent(record.resolvedHealthPercentage, digits: 2))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(PulsePalette.healthColor(record.resolvedHealthPercentage))
                                Text("\(PulseFormat.number(record.nominalChargeCapacity, digits: 0)) mAh · \(PulseFormat.int(record.cycleCount)) 次")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(PulsePalette.secondaryText)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(PulsePalette.tertiaryText)
                        }
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if record.id != filtered.suffix(30).last?.id {
                        Divider().opacity(0.4)
                    }
                }
            }
        }
    }
}

enum TemperatureChartMode: String, CaseIterable, Identifiable {
    case temperature
    case cycles

    var id: String { rawValue }

    var title: String {
        switch self {
        case .temperature: return "温度极值"
        case .cycles: return "循环增长"
        }
    }
}
