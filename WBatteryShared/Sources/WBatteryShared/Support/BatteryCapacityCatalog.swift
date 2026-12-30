import Foundation

/// 机型 → 电池额定（设计）容量目录。
/// 用途：原生 Analytics 日志只带 hardware identifier，不带设计容量；
/// 导入时按标识补全机型名与额定容量，才能计算「真实健康度」。
public struct BatteryCapacityEntry: Sendable, Hashable {
    public var hardwareIdentifiers: [String]
    public var modelName: String
    public var designCapacity: Double
    public var kind: DeviceKind

    public init(hardwareIdentifiers: [String], modelName: String, designCapacity: Double, kind: DeviceKind) {
        self.hardwareIdentifiers = hardwareIdentifiers
        self.modelName = modelName
        self.designCapacity = designCapacity
        self.kind = kind
    }
}

public enum BatteryCapacityCatalog {
    public struct Resolution: Sendable, Hashable {
        public var modelName: String?
        public var designCapacity: Double?
        public var source: String?

        public init(modelName: String? = nil, designCapacity: Double? = nil, source: String? = nil) {
            self.modelName = modelName
            self.designCapacity = designCapacity
            self.source = source
        }
    }

    /// 主流 iPhone 与 Apple Watch 的额定容量（mAh）。
    public static let entries: [BatteryCapacityEntry] = [
        // iPhone 8 - X
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone10,1", "iPhone10,4"], modelName: "iPhone 8", designCapacity: 1821, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone10,2", "iPhone10,5"], modelName: "iPhone 8 Plus", designCapacity: 2675, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone10,3", "iPhone10,6"], modelName: "iPhone X", designCapacity: 2716, kind: .iphone),
        // XS / XR
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone11,2"], modelName: "iPhone XS", designCapacity: 2658, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone11,4", "iPhone11,6"], modelName: "iPhone XS Max", designCapacity: 3174, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone11,8"], modelName: "iPhone XR", designCapacity: 2942, kind: .iphone),
        // 11
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone12,1"], modelName: "iPhone 11", designCapacity: 3110, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone12,3"], modelName: "iPhone 11 Pro", designCapacity: 3046, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone12,5"], modelName: "iPhone 11 Pro Max", designCapacity: 3969, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone12,8"], modelName: "iPhone SE (2nd)", designCapacity: 1821, kind: .iphone),
        // 12
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone13,1"], modelName: "iPhone 12 mini", designCapacity: 2227, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone13,2"], modelName: "iPhone 12", designCapacity: 2815, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone13,3"], modelName: "iPhone 12 Pro", designCapacity: 2815, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone13,4"], modelName: "iPhone 12 Pro Max", designCapacity: 3687, kind: .iphone),
        // 13
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,4"], modelName: "iPhone 13 mini", designCapacity: 2406, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,5"], modelName: "iPhone 13", designCapacity: 3227, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,2"], modelName: "iPhone 13 Pro", designCapacity: 3095, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,3"], modelName: "iPhone 13 Pro Max", designCapacity: 4352, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,6"], modelName: "iPhone SE (3rd)", designCapacity: 2018, kind: .iphone),
        // 14
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,7"], modelName: "iPhone 14", designCapacity: 3279, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone14,8"], modelName: "iPhone 14 Plus", designCapacity: 4325, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone15,2"], modelName: "iPhone 14 Pro", designCapacity: 3200, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone15,3"], modelName: "iPhone 14 Pro Max", designCapacity: 4323, kind: .iphone),
        // 15
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone15,4"], modelName: "iPhone 15", designCapacity: 3349, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone15,5"], modelName: "iPhone 15 Plus", designCapacity: 4383, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone16,1"], modelName: "iPhone 15 Pro", designCapacity: 3274, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone16,2"], modelName: "iPhone 15 Pro Max", designCapacity: 4441, kind: .iphone),
        // 16
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone17,1"], modelName: "iPhone 16 Pro", designCapacity: 3582, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone17,2"], modelName: "iPhone 16 Pro Max", designCapacity: 4685, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone17,3"], modelName: "iPhone 16", designCapacity: 3561, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone17,4"], modelName: "iPhone 16 Plus", designCapacity: 4674, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone17,5"], modelName: "iPhone 16e", designCapacity: 3961, kind: .iphone),
        // 17 / Air
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone18,1"], modelName: "iPhone 17 Pro", designCapacity: 3988, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone18,2"], modelName: "iPhone 17 Pro Max", designCapacity: 4823, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone18,3"], modelName: "iPhone 17", designCapacity: 3692, kind: .iphone),
        BatteryCapacityEntry(hardwareIdentifiers: ["iPhone18,4"], modelName: "iPhone Air", designCapacity: 3149, kind: .iphone),

        // Apple Watch（按机型名匹配，旧库会带 device_model_name）
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 3 38mm", designCapacity: 279, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 3 42mm", designCapacity: 352, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 4 40mm", designCapacity: 224.9, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 4 44mm", designCapacity: 291.8, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 5 40mm", designCapacity: 245, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 5 44mm", designCapacity: 296, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 6 40mm", designCapacity: 265.9, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 6 44mm", designCapacity: 303.8, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch SE 40mm", designCapacity: 245, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch SE 44mm", designCapacity: 296, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 7 41mm", designCapacity: 284, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 7 45mm", designCapacity: 308, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 8 41mm", designCapacity: 282, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 8 45mm", designCapacity: 308, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: ["Watch6,18"], modelName: "Apple Watch Ultra", designCapacity: 542, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 9 41mm", designCapacity: 282, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 9 45mm", designCapacity: 308, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: ["Watch7,5"], modelName: "Apple Watch Ultra 2", designCapacity: 564, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 10 42mm", designCapacity: 318, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 10 46mm", designCapacity: 334, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 11 42mm", designCapacity: 318, kind: .watch),
        BatteryCapacityEntry(hardwareIdentifiers: [], modelName: "Apple Watch Series 11 46mm", designCapacity: 334, kind: .watch)
    ]

    public static func entry(hardwareIdentifier: String?) -> BatteryCapacityEntry? {
        guard let hardwareIdentifier, !hardwareIdentifier.isEmpty else { return nil }
        let key = hardwareIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return entries.first { entry in
            entry.hardwareIdentifiers.contains { $0.lowercased() == key }
        }
    }

    public static func entry(modelName: String?) -> BatteryCapacityEntry? {
        guard let modelName, !modelName.isEmpty else { return nil }
        let key = normalized(modelName)
        return entries.first { normalized($0.modelName) == key }
    }

    /// 解析顺序：硬件标识 → 机型名 → 系统健康度反推。
    /// 反推只在日志自带 MaximumCapacityPercent 时使用，保证至少能显示健康度。
    public static func resolve(
        hardwareIdentifier: String?,
        modelName: String?,
        deviceKind: DeviceKind,
        ncc: Double?,
        maximumCapacityPercent: Double?
    ) -> Resolution {
        if let match = entry(hardwareIdentifier: hardwareIdentifier) {
            return Resolution(modelName: match.modelName, designCapacity: match.designCapacity, source: "catalog")
        }
        if let match = entry(modelName: modelName) {
            return Resolution(modelName: match.modelName, designCapacity: match.designCapacity, source: "catalog")
        }
        if let ncc, ncc > 0,
           let percent = maximumCapacityPercent,
           percent > 50, percent < 130 {
            return Resolution(
                modelName: modelName,
                designCapacity: (ncc / (percent / 100.0)).rounded(),
                source: "settings_percent"
            )
        }
        return Resolution(modelName: modelName, designCapacity: nil, source: nil)
    }

    public static func displayName(
        hardwareIdentifier: String?,
        modelName: String?,
        deviceKind: DeviceKind
    ) -> String? {
        if let match = entry(hardwareIdentifier: hardwareIdentifier) { return match.modelName }
        if let match = entry(modelName: modelName) { return match.modelName }
        return modelName
    }

    private static func normalized(_ value: String) -> String {
        value
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")
    }
}
