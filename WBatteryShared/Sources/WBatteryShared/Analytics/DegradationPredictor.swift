import Foundation

public struct DegradationReport: Sendable, Hashable {
    public var isPlateau: Bool = true
    public var slopePerCycle: Double?
    public var slopePerDay: Double?
    public var monthlyLossPercent: Double?
    public var lossPer100CyclesMAh: Double?
    public var remainingCycles: Int?
    public var predictedDate: Date?
    public var confidenceLowDate: Date?
    public var confidenceHighDate: Date?
    public var currentHealth: Double?
    public var currentCycleCount: Int?
    public var spanDays: Int = 0
    public var cycleSpan: Int = 0
    public var sampleCount: Int = 0
    public var message: String = ""

    public init() {}
}

/// Theil-Sen 中位斜率衰减拟合与 80% 寿命预测。
/// 平台期/爬升期（样本跨度不足、循环跨度不足或斜率趋于非负）时明确返回 plateau，不输出虚假报废日期。
public enum DegradationPredictor {
    public static let minimumSpanDays = 30
    public static let minimumCycleSpan = 25
    public static let plateauSlopeThreshold = -0.001
    public static let endOfLifeHealth = 80.0

    public static func predict(
        points: [StabilityPoint],
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> DegradationReport {
        var report = DegradationReport()
        let sorted = points.sorted { $0.date < $1.date }
        report.sampleCount = sorted.count

        let samples = sorted.compactMap { point -> (date: Date, cycle: Int, health: Double, ncc: Double?)? in
            guard let health = point.healthPercentage, let cycle = point.cycleCount, health > 0 else { return nil }
            return (point.date, cycle, health, point.nominalChargeCapacity)
        }

        guard samples.count >= 3, let first = samples.first, let last = samples.last else {
            report.message = "样本不足，暂不评估衰减趋势"
            return report
        }

        report.spanDays = calendar.dateComponents([.day], from: first.date, to: last.date).day ?? 0
        report.cycleSpan = last.cycle - first.cycle
        report.currentHealth = last.health
        report.currentCycleCount = last.cycle

        guard report.spanDays >= minimumSpanDays, report.cycleSpan >= minimumCycleSpan else {
            report.message = "样本跨度不足（需 ≥30 天且 ≥25 次循环），暂不输出寿命预测"
            return report
        }

        let cycles = samples.map { Double($0.cycle) }
        let health = samples.map { $0.health }
        guard let slopePerCycle = theilSenSlope(x: cycles, y: health) else {
            report.message = "无法拟合有效斜率"
            return report
        }
        report.slopePerCycle = slopePerCycle

        guard slopePerCycle < plateauSlopeThreshold else {
            report.message = "当前处于容量平台/爬升期，暂无明显衰减趋势"
            return report
        }

        let dayOffsets = samples.map { Double(calendar.dateComponents([.day], from: first.date, to: $0.date).day ?? 0) }
        report.slopePerDay = theilSenSlope(x: dayOffsets, y: health)
        if let slopePerDay = report.slopePerDay {
            report.monthlyLossPercent = abs(slopePerDay * 30)
        }

        let nccSamples = samples.compactMap { sample -> (Double, Double)? in
            guard let ncc = sample.ncc, ncc > 0 else { return nil }
            return (Double(sample.cycle), ncc)
        }
        if nccSamples.count >= 3 {
            if let nccSlope = theilSenSlope(x: nccSamples.map(\.0), y: nccSamples.map(\.1)) {
                report.lossPer100CyclesMAh = abs(nccSlope * 100)
            }
        }

        let healthHeadroom = last.health - endOfLifeHealth
        let remainingCycles = max(0, healthHeadroom / abs(slopePerCycle))
        report.remainingCycles = Int(remainingCycles.rounded())

        let dailyCycleRate = Double(report.cycleSpan) / Double(max(report.spanDays, 1))
        if dailyCycleRate > 0 {
            let daysToThreshold = remainingCycles / dailyCycleRate
            report.predictedDate = calendar.date(byAdding: .day, value: Int(daysToThreshold.rounded()), to: referenceDate)

            let slopes = pairSlopes(x: cycles, y: health).filter { $0 < plateauSlopeThreshold }.sorted()
            if slopes.count >= 4 {
                let lowSlope = RobustStatistics.quantile(slopes, 0.15) ?? slopes[0]
                let highSlope = RobustStatistics.quantile(slopes, 0.85) ?? slopes[slopes.count - 1]
                let lowDays = healthHeadroom / abs(lowSlope) / dailyCycleRate
                let highDays = healthHeadroom / abs(highSlope) / dailyCycleRate
                report.confidenceLowDate = calendar.date(byAdding: .day, value: Int(highDays.rounded()), to: referenceDate)
                report.confidenceHighDate = calendar.date(byAdding: .day, value: Int(lowDays.rounded()), to: referenceDate)
            }
        }

        report.isPlateau = false
        report.message = "按 Theil-Sen 稳健斜率外推"
        return report
    }

    public static func theilSenSlope(x: [Double], y: [Double]) -> Double? {
        let slopes = pairSlopes(x: x, y: y)
        guard !slopes.isEmpty else { return nil }
        return RobustStatistics.median(slopes)
    }

    private static func pairSlopes(x: [Double], y: [Double]) -> [Double] {
        guard x.count == y.count, x.count >= 2 else { return [] }
        var slopes: [Double] = []
        slopes.reserveCapacity(x.count * (x.count - 1) / 2)
        for i in 0..<(x.count - 1) {
            for j in (i + 1)..<x.count {
                let deltaX = x[j] - x[i]
                guard abs(deltaX) > .ulpOfOne else { continue }
                slopes.append((y[j] - y[i]) / deltaX)
            }
        }
        return slopes
    }
}
