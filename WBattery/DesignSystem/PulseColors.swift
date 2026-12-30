import SwiftUI
import WBatteryShared

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1
            )
        })
    }
}

/// 语义色彩 Token（支持深浅色自适应）。
enum PulsePalette {
    static let emerald = Color(light: 0x10B981, dark: 0x34D399)
    static let cyan = Color(light: 0x0EA5E9, dark: 0x38BDF8)
    static let indigo = Color(light: 0x6366F1, dark: 0x818CF8)
    static let amber = Color(light: 0xF59E0B, dark: 0xFBBF24)
    static let coral = Color(light: 0xEF4444, dark: 0xF87171)
    static let ice = Color(light: 0x06B6D4, dark: 0x67E8F9)

    static let pageBackground = Color(uiColor: .systemGroupedBackground)
    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    static let insetBackground = Color(uiColor: .tertiarySystemGroupedBackground)
    static let separator = Color(uiColor: .separator)
    static let solidGlassFallback = Color(uiColor: .secondarySystemBackground)

    static let primaryText = Color(uiColor: .label)
    static let secondaryText = Color(uiColor: .secondaryLabel)
    static let tertiaryText = Color(uiColor: .tertiaryLabel)

    static func healthColor(_ health: Double?) -> Color {
        guard let health else { return secondaryText }
        switch health {
        case 95...: return emerald
        case 90..<95: return cyan
        case 85..<90: return amber
        case 80..<85: return amber
        default: return coral
        }
    }

    static func stabilityColor(rank: String?) -> Color {
        switch rank {
        case "S": return emerald
        case "A": return cyan
        case "B": return indigo
        case "C": return amber
        case "D": return coral
        default: return secondaryText
        }
    }

    static func severityColor(_ severity: GapSeverity) -> Color {
        switch severity {
        case .ok: return emerald
        case .warning: return amber
        case .critical: return coral
        }
    }

    static func deviceColor(_ device: DeviceKind) -> Color {
        device == .watch ? indigo : cyan
    }

    static func temperatureColor(_ value: Double?) -> Color {
        guard let value else { return secondaryText }
        if value < 10 { return ice }
        if value > 45 { return coral }
        return primaryText
    }
}
