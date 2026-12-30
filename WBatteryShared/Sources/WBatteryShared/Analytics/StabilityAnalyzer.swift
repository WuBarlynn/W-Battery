import Foundation

public struct StabilityPoint: Sendable, Hashable {
    public var date: Date
    public var minimumFCC: Int?
    public var maximumFCC: Int?
    public var nominalChargeCapacity: Double?
    public var appleRawMaxCapacity: Double?
    public var qmaxCell0: Double?
    public var minimumTemperatureC: Double?
    public var healthPercentage: Double?
    public var cycleCount: Int?

    public init(
        date: Date,
        minimumFCC: Int? = nil,
        maximumFCC: Int? = nil,
        nominalChargeCapacity: Double? = nil,
        appleRawMaxCapacity: Double? = nil,
        qmaxCell0: Double? = nil,
        minimumTemperatureC: Double? = nil,
        healthPercentage: Double? = nil,
        cycleCount: Int? = nil
    ) {
        self.date = date
        self.minimumFCC = minimumFCC
        self.maximumFCC = maximumFCC
        self.nominalChargeCapacity = nominalChargeCapacity
        self.appleRawMaxCapacity = appleRawMaxCapacity
        self.qmaxCell0 = qmaxCell0
        self.minimumTemperatureC = minimumTemperatureC
        self.healthPercentage = healthPercentage
        self.cycleCount = cycleCount
    }
}

public struct ThermalFCCAnomaly: Sendable, Hashable, Identifiable {
    public var id: Date { date }
    public var date: Date
    public var minimumFCC: Int
    public var previousMinimumFCC: Int
    public var delta: Int
    public var minimumTemperatureC: Double?
    public var previousMinimumTemperatureC: Double?
    public var temperatureDropC: Double?
    public var reasons: [String]

    public init(
        date: Date,
        minimumFCC: Int,
        previousMinimumFCC: Int,
        delta: Int,
        minimumTemperatureC: Double?,
        previousMinimumTemperatureC: Double?,
        temperatureDropC: Double?,
        reasons: [String]
    ) {
        self.date = date
        self.minimumFCC = minimumFCC
        self.previousMinimumFCC = previousMinimumFCC
        self.delta = delta
        self.minimumTemperatureC = minimumTemperatureC
        self.previousMinimumTemperatureC = previousMinimumTemperatureC
        self.temperatureDropC = temperatureDropC
        self.reasons = reasons
    }
}

public struct DailyStabilitySample: Sendable, Hashable, Identifiable {
    public var id: Date { date }
    public var date: Date
    public var nominalMedian: Double
    public var mad: Double
    public var robustCV: Double
    public var lowerBand: Double
    public var upperBand: Double
    public var score: Double?
    public var rank: String?
    public var sampleCount: Int
    public var rawMaxMedian: Double?
    public var rawMaxMAD: Double?

    public init(
        date: Date,
        nominalMedian: Double,
        mad: Double,
        robustCV: Double,
        lowerBand: Double,
        upperBand: Double,
        score: Double?,
        rank: String?,
        sampleCount: Int,
        rawMaxMedian: Double?,
        rawMaxMAD: Double?
    ) {
        self.date = date
        self.nominalMedian = nominalMedian
        self.mad = mad
        self.robustCV = robustCV
        self.lowerBand = lowerBand
        self.upperBand = upperBand
        self.score = score
        self.rank = rank
        self.sampleCount = sampleCount
        self.rawMaxMedian = rawMaxMedian
        self.rawMaxMAD = rawMaxMAD
    }
}

public struct StabilityAnalysisReport: Sendable {
    public var anomalies: [ThermalFCCAnomaly] = []
    public var anomalyDates: Set<Date> = []
    /// 日期 → 触发该段 MinimumFCC 锁死的低温事件日期（继承传播）
    public var inheritedAnomalySources: [Date: Date] = [:]
    public var dailySamples: [DailyStabilitySample] = []
    public var latestScore: Double?
    public var latestRank: String?
    public var latestNominalMedian: Double?
    public var latestMAD: Double?
    public var latestRobustCV: Double?
    public var maximumFCC: Int?
    public var minimumFCC: Int?
    public var historicalAmplitude: Int?
    public var thermalLockedIn: Bool = false
    public var sampleCount: Int = 0

    public init() {}

    public var latestSample: DailyStabilitySample? { dailySamples.last }

    public var amplitudeText: String {
        guard let historicalAmplitude else { return "—" }
        return "\(historicalAmplitude) mAh"
    }
}

public enum CellStabilityRank {
    public static func rank(for score: Double) -> String {
        switch score {
        case 92...: return "S"
        case 82..<92: return "A"
        case 70..<82: return "B"
        case 55..<70: return "C"
        default: return "D"
        }
    }

    public static func descriptor(for rank: String) -> String {
        switch rank {
        case "S": return "极稳"
        case "A": return "稳定"
        case "B": return "正常"
        case "C": return "偏大"
        default: return "异常波动"
        }
    }
}

/// 温度感知 FCC 异常检测 + 30 日 Median/MAD 双轨稳定性算法。
public enum StabilityAnalyzer {
    public static let windowDays = 30
    public static let minimumFCCDrop: Int = 100
    public static let temperatureGateThreshold: Double = 15.0
    public static let temperatureDropThreshold: Double = -2.0
    public static let fccToNCCTolerance = 0.85
    public static let fccToQmaxTolerance = 0.82
    public static let concurrentStabilityTolerance = 0.015

    public static func analyze(
        points: [StabilityPoint],
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> StabilityAnalysisReport {
        let sorted = points.sorted { $0.date < $1.date }
        var report = StabilityAnalysisReport()
        report.sampleCount = sorted.count
        report.anomalies = detectThermalFCCAnomalies(in: sorted, calendar: calendar)
        report.anomalyDates = Set(report.anomalies.map(\.date))
        report.inheritedAnomalySources = inheritanceMap(points: sorted, anomalies: report.anomalies)
        report.thermalLockedIn = !report.anomalies.isEmpty
        report.dailySamples = dailySamples(points: sorted, calendar: calendar)

        let latest = latestWindowMetrics(points: sorted, referenceDate: referenceDate, calendar: calendar)
        report.latestScore = latest?.score
        report.latestRank = latest?.rank
        report.latestNominalMedian = latest?.median
        report.latestMAD = latest?.mad
        report.latestRobustCV = latest?.robustCV

        if let last = sorted.last {
            if let maxFCC = last.maximumFCC, maxFCC > 0 { report.maximumFCC = maxFCC }
            if let minFCC = last.minimumFCC, minFCC > 0 { report.minimumFCC = minFCC }
            if let maxFCC = report.maximumFCC, let minFCC = report.minimumFCC, maxFCC >= minFCC {
                report.historicalAmplitude = maxFCC - minFCC
            }
        }
        return report
    }

    public static func detectThermalFCCAnomalies(
        in points: [StabilityPoint],
        calendar: Calendar = .current
    ) -> [ThermalFCCAnomaly] {
        guard points.count >= 2 else { return [] }
        var anomalies: [ThermalFCCAnomaly] = []

        for index in 1..<points.count {
            let current = points[index]
            let previous = points[index - 1]
            guard let minFCC = current.minimumFCC, minFCC > 0,
                  let previousMinFCC = previous.minimumFCC, previousMinFCC > 0 else { continue }

            let delta = minFCC - previousMinFCC
            guard delta < -minimumFCCDrop else { continue }

            var reasons: [String] = []
            var temperatureGate = false
            var temperatureDrop: Double?

            if let currentTemp = current.minimumTemperatureC,
               let previousTemp = previous.minimumTemperatureC {
                let drop = currentTemp - previousTemp
                temperatureDrop = drop
                if drop <= temperatureDropThreshold && currentTemp < temperatureGateThreshold {
                    temperatureGate = true
                    reasons.append("最低温下降 \(String(format: "%.1f", abs(drop))) °C 且低于 15 °C")
                }
            }

            var plausibility = false
            if let ncc = current.nominalChargeCapacity, ncc > 0, Double(minFCC) / ncc < fccToNCCTolerance {
                plausibility = true
                reasons.append("MinFCC/NCC = \(String(format: "%.3f", Double(minFCC) / ncc)) < 0.85")
            } else if let qmax = current.qmaxCell0, qmax > 0, Double(minFCC) / qmax < fccToQmaxTolerance {
                plausibility = true
                reasons.append("MinFCC/Qmax = \(String(format: "%.3f", Double(minFCC) / qmax)) < 0.82")
            }

            let windowStart = max(0, index - 7)
            let windowNCC = points[windowStart...index].compactMap(\.nominalChargeCapacity).filter { $0 > 0 }
            var concurrentStable = false
            if let medianNCC = RobustStatistics.median(windowNCC), medianNCC > 0, let ncc = current.nominalChargeCapacity {
                let deviation = abs(ncc - medianNCC) / medianNCC
                if deviation < concurrentStabilityTolerance {
                    concurrentStable = true
                    reasons.append("同期 NCC 波动 \(String(format: "%.2f", deviation * 100))% < 1.5%")
                }
            }

            let satisfied = [temperatureGate, plausibility, concurrentStable].filter { $0 }.count
            let triggered = (temperatureGate && plausibility) || satisfied >= 2
            guard triggered else { continue }

            anomalies.append(
                ThermalFCCAnomaly(
                    date: current.date,
                    minimumFCC: minFCC,
                    previousMinimumFCC: previousMinFCC,
                    delta: delta,
                    minimumTemperatureC: current.minimumTemperatureC,
                    previousMinimumTemperatureC: previous.minimumTemperatureC,
                    temperatureDropC: temperatureDrop,
                    reasons: reasons
                )
            )
        }
        return anomalies
    }

    /// 一旦某条记录触发低温异常，其后保持相同 MinimumFCC 的记录都继承该事件的溯源标注。
    private static func inheritanceMap(
        points: [StabilityPoint],
        anomalies: [ThermalFCCAnomaly]
    ) -> [Date: Date] {
        guard !anomalies.isEmpty else { return [:] }
        let anomalyByDate = Dictionary(uniqueKeysWithValues: anomalies.map { ($0.date, $0) })
        var mapping: [Date: Date] = [:]
        var activeSource: ThermalFCCAnomaly?

        for point in points {
            if let anomaly = anomalyByDate[point.date] {
                activeSource = anomaly
                mapping[point.date] = anomaly.date
                continue
            }
            guard let source = activeSource,
                  let minFCC = point.minimumFCC,
                  minFCC == source.minimumFCC else {
                if let minFCC = point.minimumFCC, let source = activeSource, minFCC != source.minimumFCC {
                    activeSource = nil
                }
                continue
            }
            mapping[point.date] = source.date
        }
        return mapping
    }

    public static func dailySamples(
        points: [StabilityPoint],
        calendar: Calendar = .current
    ) -> [DailyStabilitySample] {
        guard !points.isEmpty else { return [] }
        var samples: [DailyStabilitySample] = []
        for index in points.indices {
            let date = points[index].date
            let windowStart = calendar.date(byAdding: .day, value: -windowDays, to: date) ?? date
            let window = points[...index].filter { $0.date >= windowStart }
            let ncc = window.compactMap(\.nominalChargeCapacity).filter { $0 > 0 }
            let rawMax = window.compactMap(\.appleRawMaxCapacity).filter { $0 > 0 }
            guard let median = RobustStatistics.median(ncc), median > 0 else { continue }
            let mad = RobustStatistics.medianAbsoluteDeviation(ncc, center: median) ?? 0
            let robustCV = 1.4826 * mad / median
            let rawMedian = RobustStatistics.median(rawMax)
            let rawMAD = rawMax.isEmpty ? nil : RobustStatistics.medianAbsoluteDeviation(rawMax)
            var score: Double?
            var rank: String?
            if let computed = Self.score(ncc: ncc, rawMax: rawMax) {
                score = computed.score
                rank = computed.rank
            }
            samples.append(
                DailyStabilitySample(
                    date: date,
                    nominalMedian: median,
                    mad: mad,
                    robustCV: robustCV,
                    lowerBand: median - 2 * mad,
                    upperBand: median + 2 * mad,
                    score: score,
                    rank: rank,
                    sampleCount: ncc.count,
                    rawMaxMedian: rawMedian,
                    rawMaxMAD: rawMAD
                )
            )
        }
        return samples
    }

    public static func latestWindowMetrics(
        points: [StabilityPoint],
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> (score: Double, rank: String, median: Double, mad: Double, robustCV: Double)? {
        guard let latestDate = points.last?.date else { return nil }
        let anchor = min(referenceDate, latestDate)
        let windowStart = calendar.date(byAdding: .day, value: -windowDays, to: anchor) ?? anchor
        let window = points.filter { $0.date >= windowStart && $0.date <= latestDate }
        let ncc = window.compactMap(\.nominalChargeCapacity).filter { $0 > 0 }
        let rawMax = window.compactMap(\.appleRawMaxCapacity).filter { $0 > 0 }
        guard let computed = score(ncc: ncc, rawMax: rawMax), let median = RobustStatistics.median(ncc) else {
            return nil
        }
        let mad = RobustStatistics.medianAbsoluteDeviation(ncc, center: median) ?? 0
        return (computed.score, computed.rank, median, mad, 1.4826 * mad / median)
    }

    /// CellStabilityScore = clamp(100 - NoiseIndex × 2500, 0, 100)
    /// NoiseIndex = 0.75 × RobustCV(NCC) + 0.25 × RobustCV(AppleRawMax)
    public static func score(ncc: [Double], rawMax: [Double]) -> (score: Double, rank: String)? {
        let nccValues = ncc.filter { $0 > 0 }
        guard let nccMedian = RobustStatistics.median(nccValues), nccMedian > 0 else { return nil }
        let nccMAD = RobustStatistics.medianAbsoluteDeviation(nccValues, center: nccMedian) ?? 0
        let nccCV = 1.4826 * nccMAD / nccMedian

        var noiseIndex = 0.75 * nccCV
        let rawValues = rawMax.filter { $0 > 0 }
        if let rawMedian = RobustStatistics.median(rawValues), rawMedian > 0 {
            let rawMAD = RobustStatistics.medianAbsoluteDeviation(rawValues, center: rawMedian) ?? 0
            let rawCV = 1.4826 * rawMAD / rawMedian
            noiseIndex += 0.25 * rawCV
        }
        let score = RobustStatistics.clamp(100 - noiseIndex * 2500, 0, 100)
        return (score, CellStabilityRank.rank(for: score))
    }
}
