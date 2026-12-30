import SwiftUI
import WBatteryShared

/// 无障碍降级玻璃修饰符：Reduce Transparency 时回退为不透明语义表面 + 1pt 描边。
struct PulseGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(shape.fill(PulsePalette.solidGlassFallback))
                .overlay(shape.stroke(PulsePalette.separator, lineWidth: 1))
        } else {
            content.glassEffect(interactive ? Glass.regular.interactive() : Glass.regular, in: shape)
        }
    }
}

extension View {
    /// 注意：调用前必须先完成 padding/frame，玻璃才会包裹正确尺寸。
    func pulseGlass<S: Shape>(in shape: S = Capsule(), interactive: Bool = true) -> some View {
        modifier(PulseGlassModifier(shape: shape, interactive: interactive))
    }
}

/// 设备上下文切换胶囊（iPhone / Apple Watch）。
struct PulseDeviceSwitcher: View {
    @Binding var selection: DeviceKind
    @Namespace private var glassNamespace

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 6) {
                ForEach([DeviceKind.iphone, .watch], id: \.self) { device in
                    Button {
                        withAnimation(.smooth(duration: 0.24)) { selection = device }
                    } label: {
                        Label(device.displayName, systemImage: device.symbolName)
                            .font(.subheadline.weight(.semibold))
                            .labelStyle(.titleAndIcon)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .foregroundStyle(selection == device ? PulsePalette.primaryText : PulsePalette.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pulseGlass(in: Capsule())
                    .opacity(selection == device ? 1 : 0.72)
                    .glassEffectID(device.rawValue, in: glassNamespace)
                    .accessibilityLabel(device.displayName)
                    .accessibilityAddTraits(selection == device ? [.isSelected] : [])
                }
            }
        }
    }
}

public enum TrendRange: String, CaseIterable, Sendable, Identifiable {
    case month
    case quarter
    case halfYear
    case year
    case all

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .month: return "30 天"
        case .quarter: return "3 个月"
        case .halfYear: return "6 个月"
        case .year: return "1 年"
        case .all: return "全部"
        }
    }

    func startDate(relativeTo reference: Date) -> Date? {
        let calendar = Calendar.current
        switch self {
        case .month: return calendar.date(byAdding: .day, value: -30, to: reference)
        case .quarter: return calendar.date(byAdding: .month, value: -3, to: reference)
        case .halfYear: return calendar.date(byAdding: .month, value: -6, to: reference)
        case .year: return calendar.date(byAdding: .year, value: -1, to: reference)
        case .all: return nil
        }
    }
}

struct PulseRangePicker: View {
    @Binding var selection: TrendRange
    @Namespace private var glassNamespace

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(TrendRange.allCases) { range in
                    Button {
                        withAnimation(.smooth(duration: 0.22)) { selection = range }
                    } label: {
                        Text(range.title)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .foregroundStyle(selection == range ? PulsePalette.primaryText : PulsePalette.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pulseGlass(in: Capsule())
                    .glassEffectID(range.id, in: glassNamespace)
                }
            }
        }
    }
}

/// 仅图标玻璃按钮（44pt 命中热区）。
struct PulseIconButton: View {
    let systemName: String
    let accessibilityLabel: String
    var tint: Color = PulsePalette.primaryText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
        }
        .buttonStyle(.plain)
        .pulseGlass(in: Circle())
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .accessibilityLabel(accessibilityLabel)
    }
}

/// 状态胶囊（实色，不参与玻璃层，避免密集文字叠在玻璃上）。
struct PulseStatusPill: View {
    let text: String
    var tint: Color = PulsePalette.cyan
    var symbol: String?

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol).font(.caption2)
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(tint.opacity(0.14)))
    }
}
