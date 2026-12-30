import Foundation

/// App Group 共享容器与收件箱路径常量。主 App 与 Share Extension 共用同一套目录约定。
public enum AppGroupConstants {
    /// 默认 App Group；可在 xcodebuild 时通过 APP_GROUP_ID 覆盖，
    /// 运行期从 Info.plist 的 WBatteryAppGroup 读取，便于企业签名使用自有 Group。
    public static let defaultIdentifier = "group.com.wubarlynn.wbattery"
    public static var identifier: String {
        (Bundle.main.object(forInfoDictionaryKey: "WBatteryAppGroup") as? String) ?? defaultIdentifier
    }
    public static let sharedInboxDirectoryName = "SharedInbox"
    public static let pendingCompanionsDirectoryName = "PendingCompanions"
    public static let manifestFileName = "manifest.json"
    public static let filesDirectoryName = "files"
    public static let urlScheme = "wbattery"

    public static func containerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    public static func inboxRootURL() -> URL? {
        guard let container = containerURL() else { return nil }
        return container.appendingPathComponent(sharedInboxDirectoryName, isDirectory: true)
    }

    public static func pendingCompanionsURL() -> URL? {
        guard let root = inboxRootURL() else { return nil }
        return root.appendingPathComponent(pendingCompanionsDirectoryName, isDirectory: true)
    }

    public static func batchDirectoryURL(batchID: UUID) -> URL? {
        guard let root = inboxRootURL() else { return nil }
        return root.appendingPathComponent(batchID.uuidString, isDirectory: true)
    }

    public static func batchFilesURL(batchID: UUID) -> URL? {
        batchDirectoryURL(batchID: batchID)?.appendingPathComponent(filesDirectoryName, isDirectory: true)
    }

    /// 主 App 拉起链接，例如 wbattery://import?batch=<uuid>
    public static func importURL(batchID: UUID) -> URL? {
        URL(string: "\(urlScheme)://import?batch=\(batchID.uuidString)")
    }
}
