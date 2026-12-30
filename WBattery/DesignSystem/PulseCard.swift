import SwiftUI

/// 统一语义卡片：20pt 连续圆角 + 16pt 内边距 + 标题行。
struct PulseCard<Content: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    var accent: Color = PulsePalette.cyan
    var content: () -> Content
    var trailing: () -> Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        accent: Color = PulsePalette.cyan,
        @ViewBuilder trailing: @escaping () -> Trailing,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.accent = accent
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Capsule()
                    .fill(accent)
                    .frame(width: 4, height: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(PulsePalette.primaryText)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
                }
                Spacer(minLength: 8)
                trailing()
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PulsePalette.cardBackground)
        )
    }
}

extension PulseCard where Trailing == EmptyView {
    init(
        _ title: String,
        subtitle: String? = nil,
        accent: Color = PulsePalette.cyan,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(title, subtitle: subtitle, accent: accent, trailing: { EmptyView() }, content: content)
    }
}

/// 卡片内嵌子块。
struct PulseInset<Content: View>: View {
    var tint: Color = PulsePalette.insetBackground
    var content: () -> Content

    init(tint: Color = PulsePalette.insetBackground, @ViewBuilder content: @escaping () -> Content) {
        self.tint = tint
        self.content = content
    }

    var body: some View {
        content()
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint)
            )
    }
}

/// 指标单元格。
struct PulseMetric: View {
    let label: String
    let value: String
    var unit: String?
    var tint: Color = PulsePalette.primaryText
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                if let unit {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(PulsePalette.secondaryText)
                }
            }
            if let caption {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.tertiaryText)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 空态占位。
struct PulseEmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(PulsePalette.secondaryText)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PulsePalette.primaryText)
            Text(message)
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }
}
