import Foundation
import UIKit
import WBatteryShared

/// 运行期诊断：用于排查企业签名下的 App Group 与导入问题。
enum PulseDiagnostics {
    static var bundleID: String { Bundle.main.bundleIdentifier ?? "—" }

    static var appGroupID: String { AppGroupConstants.identifier }

    static var configuredAppGroupID: String { AppGroupConstants.configuredIdentifier }

    static var grantedAppGroups: [String] { AppGroupConstants.grantedAppGroups }

    static var entitlementReaderAvailable: Bool { AppGroupEntitlementReader.isAvailable }

    static var appGroupAvailable: Bool { AppGroupConstants.containerURL() != nil }

    static var containerPath: String {
        AppGroupConstants.containerURL()?.path ?? "不可用（签名未授予该 Group）"
    }

    static var extensionEmbedded: Bool {
        guard let plugins = Bundle.main.builtInPlugInsURL else { return false }
        return FileManager.default.fileExists(
            atPath: plugins.appendingPathComponent("WBatteryShareExtension.appex").path
        )
    }

    static var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    static func report(
        recordCount: Int,
        batchCount: Int,
        pendingFileCount: Int,
        inboxBatchCount: Int = 0,
        lastBatchSummary: String = "无",
        importStage: String = "空闲",
        importError: String? = nil
    ) -> String {
        """
        W Battery 诊断报告
        版本: \(versionText)
        系统: iOS \(UIDevice.current.systemVersion) · \(UIDevice.current.model)
        Bundle ID: \(bundleID)
        App Group 配置: \(configuredAppGroupID)
        App Group 实际: \(appGroupID)
        签名授予的 Group: \(grantedAppGroups.isEmpty ? "无" : grantedAppGroups.joined(separator: ", "))
        签名读取接口: \(entitlementReaderAvailable ? "可用" : "不可用")
        App Group 容器: \(appGroupAvailable ? "可用" : "不可用")
        容器路径: \(containerPath)
        分享扩展: \(extensionEmbedded ? "已嵌入" : "缺失")
        记录数: \(recordCount)
        导入批次数: \(batchCount)
        当前待处理文件: \(pendingFileCount)
        收件箱待处理批次: \(inboxBatchCount)
        上次导入结果: \(lastBatchSummary)
        导入阶段: \(importStage)
        最近导入错误: \(importError ?? "无")
        """
    }
}
