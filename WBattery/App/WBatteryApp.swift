import SwiftUI
import SwiftData
import WBatteryShared

@main
struct WBatteryApp: App {
    @State private var appState = AppState()
    @State private var inbox = ShareInboxCoordinator()
    @State private var importEngine = BatchImportEngine()

    private let container: ModelContainer

    init() {
        #if DEBUG
        NSLog("[WBattery] groupConfigured=\(AppGroupConstants.configuredIdentifier) granted=\(AppGroupConstants.grantedAppGroups) active=\(AppGroupConstants.identifier) container=\(AppGroupConstants.containerURL()?.path ?? "nil") reader=\(AppGroupEntitlementReader.isAvailable)")
        #endif
        do {
            container = try ModelContainer(
                for: BatteryRecord.self,
                PhoneEnduranceRecord.self,
                ScreenOnEnduranceRecord.self,
                WatchEnduranceRecord.self,
                HangTraceFileRecord.self,
                HangTraceEvent.self,
                HealthHistorySnapshot.self,
                ChargePowerSession.self,
                ChargePowerSample.self,
                ChargePowerHistory.self,
                ManualResetBaseline.self,
                FileColorTag.self,
                ImportBatch.self,
                ImportedFile.self
            )
        } catch {
            fatalError("SwiftData 容器初始化失败：\(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(appState)
                .environment(inbox)
                .environment(importEngine)
                .modelContainer(container)
                .onOpenURL { url in
                    if url.isFileURL {
                        appState.pendingFileURLs = [url]
                        return
                    }
                    guard url.scheme == AppGroupConstants.urlScheme else { return }
                    let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                    if let value = components?.queryItems?.first(where: { $0.name == "batch" })?.value,
                       let batchID = UUID(uuidString: value) {
                        appState.pendingInboxBatch = batchID
                    }
                }
        }
    }
}
