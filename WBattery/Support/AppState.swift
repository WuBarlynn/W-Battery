import Foundation
import Observation
import SwiftUI
import WBatteryShared

@MainActor
@Observable
final class AppState {
    var selectedDevice: DeviceKind = .iphone
    var trendRange: TrendRange = .month
    var toastMessage: String?
    var pendingInboxBatch: UUID?
    /// 「用其它 App 打开」或拖入的文件 URL，等待导入中心消费。
    var pendingFileURLs: [URL] = []

    private var toastTask: Task<Void, Never>?

    func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }
}

/// 轻量 Glass 顶部提示。
struct PulseToastOverlay: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack {
            if let message = appState.toastMessage {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .pulseGlass(in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer()
        }
        .animation(.smooth(duration: 0.22), value: appState.toastMessage)
        .allowsHitTesting(false)
    }
}
