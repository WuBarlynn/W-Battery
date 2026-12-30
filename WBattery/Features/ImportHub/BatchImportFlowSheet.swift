import SwiftUI
import Charts
import SwiftData
import WBatteryShared

struct BatchImportFlowSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(BatchImportEngine.self) private var engine
    @Environment(AppState.self) private var appState

    @State private var finishedBatchID: UUID?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    switch engine.stage {
                    case .idle:
                        idleCard
                    case .parsing:
                        parsingCard
                    case .ready:
                        summaryCard
                        if let message = engine.errorMessage {
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(PulsePalette.coral)
                        }
                        fileListCard
                        if engine.selectedFiles.isEmpty {
                            emptySelectionCard
                        } else {
                            confirmImportButton
                        }
                    case .committing:
                        PulseCard("正在写入", subtitle: "单个 SwiftData 事务提交", accent: PulsePalette.cyan) {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("正在写入记录与批次审计…")
                                    .font(.caption)
                                    .foregroundStyle(PulsePalette.secondaryText)
                            }
                        }
                    case .finished:
                        resultCard
                    }
                }
                .padding(16)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") {
                        if engine.stage == .parsing || engine.stage == .committing { return }
                        dismiss()
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                    .disabled(engine.stage == .parsing || engine.stage == .committing)
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
        }
        .interactiveDismissDisabled(engine.stage == .parsing || engine.stage == .committing)
        .presentationDetents([.large])
        .onDisappear {
            if engine.stage == .finished { engine.reset() }
        }
    }

    /// 解析尚未开始或失败时的兜底，避免一直转圈。
    private var idleCard: some View {
        PulseCard("没有待处理文件", subtitle: "解析未开始", accent: PulsePalette.amber) {
            Text(engine.errorMessage ?? "没有收到可解析的文件。请关闭后重新选择文件或重新分享。")
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button("关闭") { dismiss() }
                .buttonStyle(.glass)
                .frame(maxWidth: .infinity)
        }
    }

    private var title: String {
        switch engine.stage {
        case .parsing: return "正在解析"
        case .ready: return "确认导入"
        case .committing: return "正在写入"
        case .finished: return "导入完成"
        case .idle: return "导入"
        }
    }

    private var parsingCard: some View {
        PulseCard("批量预解析", subtitle: "不写入数据库，仅生成预览", accent: PulsePalette.cyan) {
            ProgressView(value: engine.progressValue)
                .tint(PulsePalette.cyan)
            Text(engine.progressText)
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
            Text("双哈希（MD5 + SHA-256）计算、格式识别与去重校验均在本地完成。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.tertiaryText)
        }
    }

    private var summaryCard: some View {
        let total = engine.importedFileCount + engine.duplicateFileCount + engine.noDataFileCount + engine.failedFileCount
        return PulseCard("可确认预览", subtitle: "勾选需要写入的文件", accent: PulsePalette.emerald) {
            HStack(spacing: 10) {
                PulseMetric(label: "文件总数", value: "\(engine.pendingFiles.count)")
                PulseMetric(label: "iPhone 记录", value: "\(engine.iphoneRecordCount)", unit: "条")
                PulseMetric(label: "Watch 记录", value: "\(engine.watchRecordCount)", unit: "条")
            }
            HStack(spacing: 8) {
                PulseStatusPill(text: "新增 \(engine.importedFileCount)", tint: PulsePalette.emerald)
                PulseStatusPill(text: "重复 \(engine.duplicateFileCount)", tint: PulsePalette.amber)
                PulseStatusPill(text: "无电池 \(engine.noDataFileCount)", tint: PulsePalette.secondaryText)
                PulseStatusPill(text: "失败 \(engine.failedFileCount)", tint: PulsePalette.coral)
            }

            if engine.overwriteDuplicates || engine.duplicateFileCount > 0 {
                Toggle(
                    isOn: Binding(
                        get: { engine.overwriteDuplicates },
                        set: { engine.setOverwriteDuplicates($0) }
                    )
                ) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("覆盖重复记录")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PulsePalette.primaryText)
                        Text("开启后按「设备 + 文件名」覆盖旧记录，而不是跳过重复文件")
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
                }
                .toggleStyle(.switch)
                .tint(PulsePalette.amber)
            }

            if engine.autoOverwriteApplied {
                Text("所选文件与既有导入重复，已自动开启覆盖：确认后按「设备 + 日期」刷新旧记录，不会重复累加。")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if total > 0 {
                Chart {
                    BarMark(x: .value("数量", engine.importedFileCount), y: .value("状态", "状态"))
                        .foregroundStyle(by: .value("分类", "新增"))
                    BarMark(x: .value("数量", engine.duplicateFileCount), y: .value("状态", "状态"))
                        .foregroundStyle(by: .value("分类", "重复"))
                    BarMark(x: .value("数量", engine.noDataFileCount), y: .value("状态", "状态"))
                        .foregroundStyle(by: .value("分类", "无电池数据"))
                    BarMark(x: .value("数量", engine.failedFileCount), y: .value("状态", "状态"))
                        .foregroundStyle(by: .value("分类", "失败"))
                }
                .chartForegroundStyleScale([
                    "新增": PulsePalette.emerald,
                    "重复": PulsePalette.amber,
                    "无电池数据": PulsePalette.secondaryText,
                    "失败": PulsePalette.coral
                ])
                .chartYAxis(.hidden)
                .chartLegend(position: .bottom, spacing: 8)
                .frame(height: 58)
            }
        }
    }

    private var fileListCard: some View {
        PulseCard("逐文件明细", subtitle: "可取消勾选任意待导入项", accent: PulsePalette.indigo) {
            ShareLink(item: engine.diagnosticReport) {
                Label("复制/分享导入诊断", systemImage: "square.and.arrow.up")
                    .font(.caption2.weight(.semibold))
            }
            .buttonStyle(.glass)
            .controlSize(.mini)

            VStack(spacing: 0) {
                ForEach(engine.pendingFiles) { file in
                    HStack(alignment: .top, spacing: 10) {
                        Button {
                            engine.toggleSelection(file.id)
                        } label: {
                            Image(systemName: file.isSelected && file.status == .parsedReady ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(file.isSelected && file.status == .parsedReady ? PulsePalette.emerald : PulsePalette.tertiaryText)
                        }
                        .buttonStyle(.plain)
                        .disabled(file.status != .parsedReady)
                        .accessibilityLabel("选择 \(file.fileName)")

                        VStack(alignment: .leading, spacing: 3) {
                            Text(file.fileName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(PulsePalette.primaryText)
                                .lineLimit(2)
                            HStack(spacing: 5) {
                                PulseStatusPill(text: file.kind.displayName, tint: PulsePalette.secondaryText)
                                if file.deviceKind != .unknown {
                                    PulseStatusPill(text: file.deviceKind.displayName, tint: PulsePalette.deviceColor(file.deviceKind))
                                }
                                if file.expectedRecordCount > 0 {
                                    PulseStatusPill(text: "\(file.expectedRecordCount) 条", tint: PulsePalette.cyan)
                                }
                            }
                            if let notice = file.notice {
                                Text(notice)
                                    .font(.caption2)
                                    .foregroundStyle(PulsePalette.amber)
                            }
                            if let error = file.errorMessage {
                                Text(error)
                                    .font(.caption2)
                                    .foregroundStyle(PulsePalette.coral)
                            }
                        }
                        Spacer(minLength: 0)
                        PulseStatusPill(
                            text: file.status.displayName,
                            tint: statusColor(file.status)
                        )
                    }
                    .padding(.vertical, 8)
                    if file.id != engine.pendingFiles.last?.id {
                        Divider().opacity(0.35)
                    }
                }
            }
        }
    }

    /// 内容区内的主确认按钮：即使底部快捷条在小屏或手势区域不可达，也始终可点。
    private var confirmImportButton: some View {
        Button(action: commitImport) {
            Label("确认导入（\(engine.selectedRecordCount) 条记录）", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.glassProminent)
        .accessibilityHint("将预览中勾选的记录写入本地数据库")
    }

    private var emptySelectionCard: some View {
        PulseCard("没有可写入的新记录", subtitle: "按钮不可用时会在这里说明原因", accent: PulsePalette.amber) {
            if engine.selectableFileCount > 0 {
                Text("已勾选 0 个文件。请在上方逐文件明细中点击左侧圆形按钮，至少勾选一个待导入文件。")
                    .font(.caption)
                    .foregroundStyle(PulsePalette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("重复 \(engine.duplicateFileCount) 个 · 无电池数据 \(engine.noDataFileCount) 个 · 失败 \(engine.failedFileCount) 个")
                .font(.caption)
                .foregroundStyle(PulsePalette.primaryText)
            Text("重复文件已按 MD5 / SHA-256 自动跳过，不会产生脏数据。若这份数据库确实需要重新覆盖，请先删除对应记录或换一个文件名后再导入。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if engine.failedFileCount > 0 {
                Text("失败文件请在下方逐文件明细中查看原因；常见原因是文件损坏、只选到了 -wal/-shm，或不是 SQLite 数据库。")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if engine.duplicateFileCount > 0 {
                Button {
                    engine.setOverwriteDuplicates(true)
                } label: {
                    Label("重新导入 \(engine.duplicateFileCount) 个重复文件（覆盖）", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.glassProminent)
            }
        }
    }

    private func commitImport() {
        finishedBatchID = engine.commit(context: context)
        if let finishedBatchID {
            appState.showToast("已写入批次 \(finishedBatchID.uuidString.prefix(8))")
        }
    }

    private func statusColor(_ status: ImportedFileStatus) -> Color {
        switch status {
        case .parsedReady: return PulsePalette.emerald
        case .imported: return PulsePalette.emerald
        case .skippedDuplicate: return PulsePalette.amber
        case .skippedNoBatteryData: return PulsePalette.secondaryText
        case .failed: return PulsePalette.coral
        case .pending: return PulsePalette.tertiaryText
        }
    }

    private var resultCard: some View {
        PulseCard("导入结果", subtitle: "已生成批次审计记录", accent: PulsePalette.emerald) {
            HStack(spacing: 10) {
                PulseMetric(label: "成功文件", value: "\(engine.pendingFiles.filter { $0.status == .imported }.count)")
                PulseMetric(label: "写入记录", value: "\(engine.pendingFiles.filter { $0.status == .imported }.reduce(0) { $0 + $1.expectedRecordCount })")
                PulseMetric(label: "跳过", value: "\(engine.duplicateFileCount + engine.noDataFileCount)")
            }
            Text("导入完成后已自动重算低温异常标记与 30 日稳健稳定分。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.secondaryText)
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 10) {
                switch engine.stage {
                case .parsing, .committing:
                    Button("取消") {
                        engine.reset()
                        dismiss()
                    }
                    .buttonStyle(.glass)
                    .frame(maxWidth: .infinity)
                case .ready:
                    Button("取消") {
                        engine.reset()
                        dismiss()
                    }
                    .buttonStyle(.glass)
                    .frame(maxWidth: .infinity)

                    Button(action: commitImport) {
                        Text("确认导入（\(engine.selectedRecordCount) 条）")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .disabled(engine.selectedFiles.isEmpty)
                    .frame(maxWidth: .infinity)
                case .finished:
                    Button("完成") {
                        dismiss()
                    }
                    .buttonStyle(.glassProminent)
                    .frame(maxWidth: .infinity)
                case .idle:
                    Button("关闭") { dismiss() }
                        .buttonStyle(.glass)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
    }
}
