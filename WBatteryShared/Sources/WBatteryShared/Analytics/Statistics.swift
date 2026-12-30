import Foundation

/// 稳健统计工具：中位数、绝对中位差、线性插值分位数。所有函数对空序列返回 nil，不产生 NaN。
public enum RobustStatistics {
    public static func median(_ values: [Double]) -> Double? {
        quantile(values, 0.5)
    }

    public static func medianAbsoluteDeviation(_ values: [Double], center: Double? = nil) -> Double? {
        guard !values.isEmpty else { return nil }
        guard let pivot = center ?? median(values) else { return nil }
        return median(values.map { abs($0 - pivot) })
    }

    public static func quantile(_ values: [Double], _ q: Double) -> Double? {
        let sorted = values.filter { $0.isFinite }.sorted()
        guard !sorted.isEmpty else { return nil }
        if sorted.count == 1 { return sorted[0] }
        let clamped = min(max(q, 0), 1)
        let position = clamped * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = Int(position.rounded(.up))
        if lower == upper { return sorted[lower] }
        let fraction = position - Double(lower)
        return sorted[lower] * (1 - fraction) + sorted[upper] * fraction
    }

    /// 1.4826 × MAD 是正态分布下标准差的稳健估计。
    public static func robustSigma(_ values: [Double]) -> Double? {
        guard let mad = medianAbsoluteDeviation(values) else { return nil }
        return 1.4826 * mad
    }

    public static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
        min(max(value, lower), upper)
    }
}
