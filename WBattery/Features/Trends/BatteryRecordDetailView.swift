import SwiftUI
import WBatteryShared

struct BatteryRecordDetailView: View {
    let record: BatteryRecord
    @State private var showRawJSON = false
    @State private var showRawLine = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PulseCard("概览", subtitle: record.fileName, accent: PulsePalette.cyan) {
                    HStack(spacing: 10) {
                        PulseMetric(
                            label: "真实健康度",
                            value: PulseFormat.percent(record.resolvedHealthPercentage, digits: 2),
                            tint: PulsePalette.healthColor(record.resolvedHealthPercentage)
                        )
                        PulseMetric(label: "NCC", value: PulseFormat.number(record.nominalChargeCapacity, digits: 0), unit: "mAh")
                        PulseMetric(label: "循环", value: PulseFormat.int(record.cycleCount), unit: "次")
                    }
                    HStack(spacing: 8) {
                        PulseStatusPill(text: record.deviceKind.displayName, tint: PulsePalette.deviceColor(record.deviceKind), symbol: record.deviceKind.symbolName)
                        PulseStatusPill(text: PulseFormat.date(record.analysisDate), tint: PulsePalette.secondaryText, symbol: "calendar")
                        PulseStatusPill(text: record.sourceKind == .legacySQLite ? "旧库迁移" : "原生日志", tint: PulsePalette.indigo)
                    }
                }

                section("容量与健康", rows: [
                    ("NominalChargeCapacity", PulseFormat.capacity(record.nominalChargeCapacity)),
                    ("NCCMin", PulseFormat.capacity(record.nccMin)),
                    ("AppleRawMaxCapacity", PulseFormat.capacity(record.appleRawMaxCapacity.map(Double.init))),
                    ("resolvedDesignCapacity", PulseFormat.capacity(record.resolvedDesignCapacity)),
                    ("healthPercentage", PulseFormat.percent(record.healthPercentage, digits: 4)),
                    ("maximumCapacityPercent", PulseFormat.percent(record.maximumCapacityPercent, digits: 1)),
                    ("MaximumFCC", PulseFormat.int(record.maximumFCC)),
                    ("MinimumFCC", PulseFormat.int(record.minimumFCC)),
                    ("QmaxCell0", PulseFormat.int(record.qmaxCell0)),
                    ("MaximumQmax", PulseFormat.int(record.maximumQmax)),
                    ("MinimumQmax", PulseFormat.int(record.minimumQmax)),
                    ("Qmax 归一化离散率", record.qmaxDispersionRatio.map { String(format: "%.2f%%", $0 * 100) } ?? "—")
                ])

                section("温度、电压与电流", rows: [
                    ("最低温", PulseFormat.temperature(record.minimumTemperatureC)),
                    ("平均温", PulseFormat.temperature(record.averageTemperatureC)),
                    ("最高温", PulseFormat.temperature(record.maximumTemperatureC)),
                    ("MaximumPackVoltage", "\(PulseFormat.int(record.maximumPackVoltageMV)) mV"),
                    ("MinimumPackVoltage", "\(PulseFormat.int(record.minimumPackVoltageMV)) mV"),
                    ("MaximumChargeCurrent", "\(PulseFormat.int(record.maximumChargeCurrentMA)) mA"),
                    ("MaximumDischargeCurrent", "\(PulseFormat.int(record.maximumDischargeCurrentMA)) mA（绝对值）"),
                    ("Daily SOC", "\(PulseFormat.number(record.dailyMinSoc, digits: 0))% ~ \(PulseFormat.number(record.dailyMaxSoc, digits: 0))%")
                ])

                section("运行与服务状态", rows: [
                    ("TotalOperatingTime", "\(PulseFormat.number(record.totalOperatingTimeHours, digits: 1)) 小时"),
                    ("batteryServiceFlags", record.serviceFlagsDescription),
                    ("originalBatteryStatus", PulseFormat.int(record.originalBatteryStatus)),
                    ("batterySerialChanged", record.batterySerialChanged == 1 ? "已更换" : "未更换"),
                    ("serviceOption", PulseFormat.int(record.serviceOption)),
                    ("batteryResetPending", record.batteryResetPending ? "是" : "否"),
                    ("hasEnduranceAnalysis", record.hasEnduranceAnalysis ? "是" : "否"),
                    ("DOFU", PulseFormat.date(record.dofuTimestamp)),
                    ("UpdateTime", PulseFormat.dateTime(record.updateTime))
                ])

                section("W Battery 稳定性算法", rows: [
                    ("低温异常标记", record.isThermalFCCAnomaly ? "是" : "否"),
                    ("异常溯源", record.thermalAnomalyReason ?? "—"),
                    ("30 日中位 NCC", PulseFormat.capacity(record.rolling30dNCCMedian)),
                    ("30 日 MAD", PulseFormat.capacity(record.rolling30dNCCMAD)),
                    ("真实稳定分", PulseFormat.number(record.cellStabilityScore, digits: 1)),
                    ("稳定等级", record.cellStabilityRank ?? "—"),
                    ("旧版等级", PulseFormat.int(record.legacyDecayStabilityGrade)),
                    ("旧版幅度", "\(PulseFormat.int(record.legacyFCCFluctuationAmplitude)) mAh")
                ])

                section("设备与文件", rows: [
                    ("系统版本", record.systemVersion ?? "—"),
                    ("硬件标识", record.hardwareIdentifier ?? "—"),
                    ("机型", record.deviceModelName ?? "—"),
                    ("Device ID", record.deviceID ?? "—"),
                    ("产品区域", [record.productSKUSuffix, record.productMarket].compactMap { $0 }.joined(separator: " · ")),
                    ("设计容量来源", [record.capacityProfileSource, record.capacityProfileVersion].compactMap { $0 }.joined(separator: " · ")),
                    ("MD5", record.fileMD5 ?? "—"),
                    ("SHA-256", record.legacySHA256 ?? "—")
                ])

                if let extra = record.extraAttributesJSON, !extra.isEmpty {
                    rawSection("未知列兜底（extraAttributesJSON）", json: extra, isPresented: $showRawJSON)
                }
                if let extra = record.batteryExtraDataJSON, !extra.isEmpty {
                    rawSection("batteryxxdata 原始 26 项", json: extra, isPresented: $showRawJSON)
                }
                if let raw = record.rawLineJSON, !raw.isEmpty {
                    rawSection("raw_line 原始行", json: raw, isPresented: $showRawLine)
                }
            }
            .padding(16)
        }
        .background(PulsePalette.pageBackground)
        .navigationTitle("记录详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section(_ title: String, rows: [(String, String)]) -> some View {
        PulseCard(title, accent: PulsePalette.cyan) {
            VStack(spacing: 0) {
                ForEach(rows, id: \.0) { row in
                    HStack(alignment: .top, spacing: 12) {
                        Text(row.0)
                            .font(.caption)
                            .foregroundStyle(PulsePalette.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.1)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(PulsePalette.primaryText)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 7)
                    if row.0 != rows.last?.0 {
                        Divider().opacity(0.35)
                    }
                }
            }
        }
    }

    private func rawSection(_ title: String, json: String, isPresented: Binding<Bool>) -> some View {
        PulseCard(title, accent: PulsePalette.indigo) {
            Button(isPresented.wrappedValue ? "收起原始数据" : "展开原始数据") {
                withAnimation(.smooth(duration: 0.2)) { isPresented.wrappedValue.toggle() }
            }
            .buttonStyle(.glass)
            .controlSize(.small)

            if isPresented.wrappedValue {
                Text(pretty(json))
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(PulsePalette.secondaryText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func pretty(_ json: String) -> String {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let prettyData = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: prettyData, encoding: .utf8) else {
            return json
        }
        return text
    }
}
