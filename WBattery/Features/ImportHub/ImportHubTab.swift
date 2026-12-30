import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import WBatteryShared

struct ImportHubTab: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(ShareInboxCoordinator.self) private var inbox
    @Environment(BatchImportEngine.self) private var engine

    @Query(sort: \ImportBatch.createdAt, order: .reverse) private var batches: [ImportBatch]
    @Query(sort: \BatteryRecord.analysisDate, order: .reverse) private var records: [BatteryRecord]
    @Query(sort: \FileColorTag.fileName) private var fileColors: [FileColorTag]
    @Query private var baselines: [ManualResetBaseline]

    @State private var isPicking = false
    @State private var showShareGuide = false
    @State private var editingDevice: DeviceKind?
    @State private var designCapacityDraft = ""
    @State private var designModelChoice = ""
    @State private var showColorEditor = false
    @State private var colorFileName = ""
    @State private var colorHue = 0.55
    @State private var colorNote = ""
    @State private var exportDocument: BackupDocument?
    @State private var isExporting = false
    @State private var exportContentType: UTType = .json

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    quickActions
                    BatchImportInlineView()
                    if AppGroupConstants.containerURL() == nil { appGroupWarningCard }
                    if inbox.hasPending { inboxCard }
                    batchHistoryCard
                    deviceProfileCard
                    fileColorCard
                    backupCard
                    diagnosticsCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("导入与档案")
            .navigationBarTitleDisplayMode(.large)
        }
        .sheet(isPresented: $showShareGuide) {
            ShareGuideSheet()
        }
        .sheet(item: $editingDevice) { device in
            designCapacitySheet(device)
        }
        .sheet(isPresented: $showColorEditor) {
            colorEditorSheet
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: exportContentType,
            defaultFilename: exportContentType == .json ? "WBattery-Backup" : "WBattery-Records"
        ) { _ in
            exportDocument = nil
        }
        .task(id: appState.pendingInboxBatch) {
            guard let batchID = appState.pendingInboxBatch else { return }
            // 冷启动经分享链接进入时，收件箱尚未刷新；先扫描再查找，避免静默退出。
            inbox.refresh()
            guard let batch = inbox.batch(for: batchID) else {
                appState.pendingInboxBatch = nil
                appState.showToast("收件箱中未找到本次分享的文件，请重新分享")
                return
            }
            guard !batch.fileURLs.isEmpty else {
                inbox.cleanup(batchID: batchID)
                appState.pendingInboxBatch = nil
                appState.showToast("分享批次为空，请重新分享")
                return
            }
            await engine.stage(urls: batch.fileURLs, entryPoint: .shareExtension, context: context)
            consumeInboxBatch(batchID)
            appState.pendingInboxBatch = nil
        }
        .task(id: appState.pendingFileURLs) {
            guard !appState.pendingFileURLs.isEmpty else { return }
            let urls = appState.pendingFileURLs
            appState.pendingFileURLs = []
            await engine.stage(urls: urls, entryPoint: .openURL, context: context)
            if engine.pendingFiles.isEmpty {
                appState.showToast(engine.errorMessage ?? "没有解析到可导入文件")
            }
        }
    }

    /// 文件已复制进解析暂存区后即可清理收件箱，避免每次启动重复触发同一批次。
    private func consumeInboxBatch(_ batchID: UUID) {
        guard engine.pendingFiles.contains(where: { $0.status != .failed }) else { return }
        inbox.cleanup(batchID: batchID)
    }

    // MARK: - 快速导入

    private var quickActions: some View {
        PulseCard("快速导入", subtitle: "三条入口统一走两阶段批量导入", accent: PulsePalette.emerald) {
            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 10) {
                    Button {
                        presentImportPicker()
                    } label: {
                        Label("选择文件导入", systemImage: "doc.badge.plus")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.glassProminent)

                    HStack(spacing: 10) {
                        Button {
                            presentImportPicker()
                        } label: {
                            Label("迁移旧库", systemImage: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.glass)

                        Button {
                            showShareGuide = true
                        } label: {
                            Label("系统分享教程", systemImage: "square.and.arrow.down")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.glass)
                    }
                }
            }

            Button {
                presentImportPicker()
            } label: {
                Label("选择文件（复制到沙盒）", systemImage: "doc.on.doc")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glass)

            Text("支持一次多选 BatteryData.sqlite + -wal + -shm，或一次框选数十份 Analytics-*.ips.ca.synced 日志。所有解析均在本地完成。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.secondaryText)

            Text("文件会由系统先复制进 App 沙盒再解析，不依赖文件提供方权限；解析结果直接显示在本页。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.tertiaryText)
        }
    }

    /// 直接用 UIKit 呈现系统文件选择器；选完后原地解析，不再弹出任何 sheet。
    private func presentImportPicker() {
        guard !isPicking else { return }
        isPicking = true
        DocumentPickerPresenter.shared.present { urls in
            isPicking = false
            let files = urls.filter { !$0.hasDirectoryPath }
            guard !files.isEmpty else { return }
            Task { @MainActor in
                await engine.stage(urls: files, entryPoint: .filePicker, context: context)
                if engine.pendingFiles.isEmpty {
                    appState.showToast(engine.errorMessage ?? "没有解析到可导入文件")
                }
            }
        }
    }

    // MARK: - 诊断

    private var diagnosticsCard: some View {
        PulseCard("导入诊断", subtitle: "签名 / App Group / 数据量", accent: PulsePalette.secondaryText) {
            VStack(spacing: 6) {
                diagnosticRow("Bundle ID", PulseDiagnostics.bundleID)
                diagnosticRow("App Group", PulseDiagnostics.appGroupID)
                diagnosticRow("签名授予", PulseDiagnostics.grantedAppGroups.isEmpty ? "无" : PulseDiagnostics.grantedAppGroups.joined(separator: ", "))
                diagnosticRow("签名接口", PulseDiagnostics.entitlementReaderAvailable ? "可用" : "不可用")
                diagnosticRow("容器状态", PulseDiagnostics.appGroupAvailable ? "可用" : "不可用")
                diagnosticRow("分享扩展", PulseDiagnostics.extensionEmbedded ? "已嵌入" : "缺失")
                diagnosticRow("数据量", "\(records.count) 条记录 · \(batches.count) 个批次")
                diagnosticRow("收件箱", inbox.hasPending ? "\(inbox.batches.count) 个待处理批次" : "空")
                diagnosticRow("待确认预览", engine.pendingFiles.isEmpty ? "无" : "\(engine.pendingFiles.count) 个文件")
                diagnosticRow("导入阶段", importStageText)
                diagnosticRow("上次导入", lastBatchSummary)
            }
            ShareLink(
                item: PulseDiagnostics.report(
                    recordCount: records.count,
                    batchCount: batches.count,
                    pendingFileCount: engine.pendingFiles.count,
                    inboxBatchCount: inbox.batches.count,
                    lastBatchSummary: lastBatchSummary,
                    importStage: importStageText,
                    importError: engine.errorMessage
                )
            ) {
                Label("导出诊断文本", systemImage: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glass)
        }
    }

    private var lastBatchSummary: String {
        guard let latest = batches.first else { return "无" }
        return "成功 \(latest.importedCount) · 重复 \(latest.skippedDuplicateCount) · 失败 \(latest.failedCount)"
    }

    private var importStageText: String {
        switch engine.stage {
        case .idle: return "空闲"
        case .parsing: return "解析中"
        case .ready: return "待确认"
        case .committing: return "写入中"
        case .finished: return "已完成"
        }
    }

    private func diagnosticRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
            Spacer(minLength: 12)
            Text(value)
                .font(.caption.monospacedDigit())
                .foregroundStyle(PulsePalette.primaryText)
                .multilineTextAlignment(.trailing)
        }
    }

    /// 企业签名/未配置 App Group 时，分享扩展无法写入共享容器，给出可执行的替代路径。
    private var appGroupWarningCard: some View {
        PulseCard("系统分享当前不可用", subtitle: "未配置 App Group", accent: PulsePalette.amber) {
            Text("当前安装包的签名未启用 App Group（\(AppGroupConstants.identifier)），系统分享无法把文件交给 W Battery。")
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text("仍可正常导入：点上方「选择文件导入」，或在「文件」App 中长按 .sqlite / .ips 文件 → 共享 → 用 W Battery 打开。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text("如需分享扩展：请在签名描述文件中为 App 与扩展同时启用 App Group \(AppGroupConstants.identifier)，并确认扩展使用自己的描述文件重新签名。")
                .font(.caption2)
                .foregroundStyle(PulsePalette.amber)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 分享收件箱

    private var inboxCard: some View {
        PulseCard("待处理收件箱", subtitle: "来自系统分享的待确认批次", accent: PulsePalette.amber) {
            ForEach(inbox.batches) { batch in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(batch.manifest.files.count) 个文件")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(PulsePalette.primaryText)
                        Text(PulseFormat.dateTime(batch.manifest.createdAt))
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
                    Spacer()
                    Button("确认导入") {
                        Task {
                            let batchID = batch.manifest.batchID
                            await engine.stage(urls: batch.fileURLs, entryPoint: .shareExtension, context: context)
                            consumeInboxBatch(batchID)
                        }
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                }
                .padding(.vertical, 4)
                if batch.id != inbox.batches.last?.id {
                    Divider().opacity(0.4)
                }
            }
        }
    }

    // MARK: - 批次历史

    private var batchHistoryCard: some View {
        PulseCard("导入批次历史", subtitle: "最近 10 次", accent: PulsePalette.cyan) {
            if batches.isEmpty {
                PulseEmptyState(symbol: "clock.arrow.circlepath", title: "还没有导入记录", message: "完成一次导入后，这里会记录逐文件成功/跳过/失败详情。")
            } else {
                VStack(spacing: 0) {
                    ForEach(batches.prefix(10)) { batch in
                        NavigationLink {
                            ImportBatchDetailView(batch: batch)
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(PulseFormat.dateTime(batch.createdAt))
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(PulsePalette.primaryText)
                                    Text("\(batch.entryPoint.displayName) · \(batch.totalFiles) 个文件")
                                        .font(.caption2)
                                        .foregroundStyle(PulsePalette.secondaryText)
                                }
                                Spacer()
                                HStack(spacing: 4) {
                                    if batch.importedCount > 0 {
                                        PulseStatusPill(text: "+\(batch.importedCount)", tint: PulsePalette.emerald)
                                    }
                                    if batch.skippedDuplicateCount > 0 {
                                        PulseStatusPill(text: "重复 \(batch.skippedDuplicateCount)", tint: PulsePalette.amber)
                                    }
                                    if batch.failedCount > 0 {
                                        PulseStatusPill(text: "失败 \(batch.failedCount)", tint: PulsePalette.coral)
                                    }
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(PulsePalette.tertiaryText)
                            }
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if batch.id != batches.prefix(10).last?.id {
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 设备档案

    private var deviceProfileCard: some View {
        PulseCard("设备档案与设计容量", subtitle: "设计容量直接影响真实健康度口径", accent: PulsePalette.indigo) {
            ForEach([DeviceKind.iphone, .watch], id: \.self) { device in
                let count = records.filter { $0.deviceKind == device }.count
                let design = DeviceProfileCatalog.designCapacity(for: device, records: records)
                HStack(spacing: 10) {
                    Image(systemName: device.symbolName)
                        .foregroundStyle(PulsePalette.deviceColor(device))
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DeviceProfileCatalog.modelName(for: device, records: records))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(PulsePalette.primaryText)
                        Text("\(count) 条记录 · 设计容量 \(PulseFormat.capacity(design))")
                            .font(.caption2)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
                    Spacer()
                    Button("调整") {
                        designCapacityDraft = design.map { String(format: "%.0f", $0) } ?? ""
                        let currentName = DeviceProfileCatalog.modelName(for: device, records: records)
                        designModelChoice = BatteryCapacityCatalog.entry(modelName: currentName) != nil ? currentName : ""
                        editingDevice = device
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                }
                .padding(.vertical, 4)
                if device == .iphone { Divider().opacity(0.4) }
            }

            if let baseline = baselines.first {
                HStack {
                    Text("观察基线")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                    Spacer()
                    Text("\(PulseFormat.percent(baseline.overviewStartHealth, digits: 2)) → \(PulseFormat.percent(baseline.overviewEndHealth, digits: 2))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(PulsePalette.primaryText)
                }
            }
        }
    }

    private func designCapacitySheet(_ device: DeviceKind) -> some View {
        NavigationStack {
            Form {
                Section("机型（预设额定容量）") {
                    Picker("机型", selection: $designModelChoice) {
                        Text("不指定").tag("")
                        ForEach(BatteryCapacityCatalog.entries.filter { $0.kind == device }, id: \.modelName) { entry in
                            Text("\(entry.modelName) · \(PulseFormat.number(entry.designCapacity, digits: 0)) mAh")
                                .tag(entry.modelName)
                        }
                    }
                    .onChange(of: designModelChoice) { _, newValue in
                        guard let entry = BatteryCapacityCatalog.entry(modelName: newValue) else { return }
                        designCapacityDraft = String(format: "%.0f", entry.designCapacity)
                    }
                }
                Section("设计容量（mAh）") {
                    TextField("例如 3692", text: $designCapacityDraft)
                        .keyboardType(.decimalPad)
                }
                Section {
                    Text("修改后会以 NCC / 设计容量 重新计算该设备全部记录的真实健康度。旧库 health_percentage 值将同步更新。")
                        .font(.caption)
                        .foregroundStyle(PulsePalette.secondaryText)
                }
            }
            .navigationTitle(device.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { editingDevice = nil }
                        .buttonStyle(.glass)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { applyDesignCapacity(for: device) }
                        .buttonStyle(.glassProminent)
                        .disabled(Double(designCapacityDraft) == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func applyDesignCapacity(for device: DeviceKind) {
        guard let design = Double(designCapacityDraft), design > 0 else { return }
        for record in records where record.deviceKind == device {
            record.resolvedDesignCapacity = design
            if !designModelChoice.isEmpty {
                record.deviceModelName = designModelChoice
            }
            if let ncc = record.nominalChargeCapacity {
                record.healthPercentage = ncc / design * 100
            }
        }
        try? context.save()
        editingDevice = nil
        appState.showToast("已更新 \(device.displayName) 设计容量")
        BatchImportEngine.recalculateStability(context: context)
    }

    // MARK: - 文件色标

    private var fileColorCard: some View {
        PulseCard("文件色标", subtitle: "为日期/文件绑定事件颜色，趋势图联动", accent: PulsePalette.amber) {
            if fileColors.isEmpty {
                PulseEmptyState(symbol: "paintpalette", title: "还没有色标", message: "标记「升级系统」「冬季低温」「更换电池」等事件。", actionTitle: "添加色标", action: openColorEditor)
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(fileColors) { tag in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(hue: tag.hue, saturation: tag.saturation, brightness: tag.brightness))
                                .frame(width: 9, height: 9)
                            Text(tag.note ?? tag.fileName)
                                .font(.caption2)
                                .foregroundStyle(PulsePalette.primaryText)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(PulsePalette.insetBackground))
                        .contextMenu {
                            Button("删除色标", role: .destructive) {
                                context.delete(tag)
                                try? context.save()
                            }
                        }
                    }
                }
                Button("添加色标") { openColorEditor() }
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        }
    }

    private func openColorEditor() {
        colorFileName = records.first?.fileName ?? ""
        colorHue = 0.55
        colorNote = ""
        showColorEditor = true
    }

    private var colorEditorSheet: some View {
        NavigationStack {
            Form {
                Section("绑定文件") {
                    TextField("Analytics-2026-12-30-...", text: $colorFileName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("标签说明") {
                    TextField("例如：冬季低温 / 升级系统", text: $colorNote)
                }
                Section("颜色") {
                    Slider(value: $colorHue, in: 0...1)
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(hue: colorHue, saturation: 0.8, brightness: 0.9))
                        .frame(height: 40)
                    HStack(spacing: 8) {
                        ForEach(Array([0.0, 0.08, 0.33, 0.55, 0.62, 0.85].enumerated()), id: \.offset) { item in
                            Button {
                                colorHue = item.element
                            } label: {
                                Circle()
                                    .fill(Color(hue: item.element, saturation: 0.8, brightness: 0.9))
                                    .frame(width: 26, height: 26)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("添加色标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showColorEditor = false }
                        .buttonStyle(.glass)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard !colorFileName.isEmpty else { return }
                        context.insert(
                            FileColorTag(
                                fileName: colorFileName,
                                hue: colorHue,
                                saturation: 0.8,
                                brightness: 0.9,
                                note: colorNote.isEmpty ? nil : colorNote
                            )
                        )
                        try? context.save()
                        showColorEditor = false
                        appState.showToast("已添加色标")
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(colorFileName.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - 备份与诊断

    private var backupCard: some View {
        PulseCard("数据备份与诊断", subtitle: "100% 本地 · 零网络请求", accent: PulsePalette.secondaryText) {
            HStack(spacing: 10) {
                Button {
                    exportDocument = BackupExporter.jsonDocument(context: context)
                    exportContentType = .json
                    isExporting = true
                } label: {
                    Label("导出 JSON", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.glass)

                Button {
                    exportDocument = BackupExporter.csvDocument(records: records)
                    exportContentType = .commaSeparatedText
                    isExporting = true
                } label: {
                    Label("导出 CSV", systemImage: "tablecells")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.glass)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("WAL 检查说明")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PulsePalette.primaryText)
                Text("若导入后缺少最近几条记录，通常是因为旧 App 尚未把 -wal 合并进主库。请同时选择 .sqlite、.sqlite-wal 与 .sqlite-shm，W Battery 会在临时副本上执行 wal_checkpoint 后读取，绝不修改原始文件。")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.secondaryText)
                Text("隐私说明：所有解析、算法与图表均在设备本地完成，不发起任何网络请求；不保存系统崩溃、基带或通讯录日志。")
                    .font(.caption2)
                    .foregroundStyle(PulsePalette.tertiaryText)
            }
        }
    }
}

extension DeviceKind: Identifiable {
    public var id: String { rawValue }
}

struct ShareGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    PulseCard("从系统「分析数据」分享", accent: PulsePalette.cyan) {
                        step("1", "设置 → 隐私与安全性 → 分析与改进 → 分析数据")
                        step("2", "搜索 Analytics-，选择最新日报")
                        step("3", "点击右上角分享按钮，选择「W Battery」")
                        step("4", "回到 App 确认预览后写入")
                    }
                    PulseCard("从「文件」App 或 AirDrop 分享", accent: PulsePalette.indigo) {
                        step("1", "在「文件」App 中长按 BatteryData.sqlite")
                        step("2", "一次多选 .sqlite、-wal、-shm 三个文件")
                        step("3", "分享 → W Battery，等待收件箱提示")
                    }
                    PulseCard("Apple Watch 日志", accent: PulsePalette.indigo) {
                        Text("手表日志通常以 .0003.ips.ca.synced 结尾，与 iPhone 日报放在同一「分析数据」列表。请确认「共享 iPhone 与手表分析」已开启。")
                            .font(.caption)
                            .foregroundStyle(PulsePalette.secondaryText)
                    }
                }
                .padding(16)
            }
            .background(PulsePalette.pageBackground)
            .navigationTitle("导入教程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func step(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(index)
                .font(.caption2.weight(.bold))
                .foregroundStyle(PulsePalette.cyan)
                .frame(width: 18, height: 18)
                .background(Circle().fill(PulsePalette.cyan.opacity(0.15)))
            Text(text)
                .font(.caption)
                .foregroundStyle(PulsePalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
