import SwiftUI
import SwiftData
import WBatteryShared

struct RootTabView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppState.self) private var appState
    @Environment(ShareInboxCoordinator.self) private var inbox
    @Environment(BatchImportEngine.self) private var importEngine

    @State private var selection: Int = 0

    init() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-WBStartTab"),
           index + 1 < arguments.count,
           let value = Int(arguments[index + 1]) {
            _selection = State(initialValue: value)
        }
        #endif
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("总览", systemImage: "gauge.open.with.lines.needle.33percent", value: 0) {
                OverviewTab()
            }
            Tab("趋势", systemImage: "chart.xyaxis.line", value: 1) {
                TrendsTab()
            }
            Tab("续航", systemImage: "bolt.batteryblock", value: 2) {
                EnduranceTab()
            }
            Tab("导入与档案", systemImage: "square.and.arrow.down.on.square", value: 3) {
                ImportHubTab()
            }
        }
        .overlay(alignment: .top) { PulseToastOverlay() }
        .onChange(of: appState.pendingInboxBatch) { _, newValue in
            if newValue != nil { selection = 3 }
        }
        .onChange(of: appState.pendingFileURLs) { _, newValue in
            if !newValue.isEmpty { selection = 3 }
        }
        .task {
            #if DEBUG
            DemoDataSeeder.seedIfRequested(context: context)
            if ProcessInfo.processInfo.arguments.contains("-WBDemoImport"),
               let url = DemoDataSeeder.makeDemoImportFile() {
                appState.pendingFileURLs = [url]
            }
            #endif
            BatchImportEngine.backfillDesignCapacities(context: context)
            inbox.refresh()
            if let first = inbox.batches.first, appState.pendingInboxBatch == nil {
                appState.pendingInboxBatch = first.manifest.batchID
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            inbox.refresh()
            if appState.pendingInboxBatch == nil, let first = inbox.batches.first {
                appState.pendingInboxBatch = first.manifest.batchID
            }
        }
    }
}
