import Foundation

/// App Group 共享容器与收件箱路径常量。主 App 与 Share Extension 共用同一套目录约定。
public enum AppGroupConstants {
    /// 默认 App Group；可在 xcodebuild 时通过 APP_GROUP_ID 覆盖。
    public static let defaultIdentifier = "group.com.wubarlynn.wbattery"

    /// 工程 / 构建配置写入 Info.plist 的期望值。
    public static let configuredIdentifier: String = {
        (Bundle.main.object(forInfoDictionaryKey: "WBatteryAppGroup") as? String) ?? defaultIdentifier
    }()

    /// 当前签名实际授予的 App Groups（部分企业签名会替换为描述文件里的 Group）。
    public static let grantedAppGroups: [String] = AppGroupEntitlementReader.grantedAppGroups()

    /// 实际可用的 App Group：优先使用已授权的容器，其次回退到配置值。
    public static let identifier: String = {
        for candidate in ([configuredIdentifier] + grantedAppGroups) where containerURL(for: candidate) != nil {
            return candidate
        }
        return configuredIdentifier
    }()

    public static let sharedInboxDirectoryName = "SharedInbox"
    public static let pendingCompanionsDirectoryName = "PendingCompanions"
    public static let manifestFileName = "manifest.json"
    public static let filesDirectoryName = "files"
    public static let urlScheme = "wbattery"

    /// 所有当前签名可访问的容器（去重，保持配置优先顺序）。
    public static let accessibleContainers: [(identifier: String, url: URL)] = {
        var seen = Set<String>()
        var result: [(String, URL)] = []
        for candidate in ([configuredIdentifier] + grantedAppGroups) where !seen.contains(candidate) {
            seen.insert(candidate)
            if let url = containerURL(for: candidate) {
                result.append((candidate, url))
            }
        }
        return result
    }()

    public static var accessibleContainerURLs: [URL] {
        accessibleContainers.map { $0.url }
    }

    /// 主 App 与分享扩展都会遍历这些收件箱，避免各自选中不同容器导致交接失败。
    public static var accessibleInboxRootURLs: [URL] {
        accessibleContainerURLs.map { $0.appendingPathComponent(sharedInboxDirectoryName, isDirectory: true) }
    }

    public static func containerURL(for group: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }

    public static func containerURL() -> URL? {
        containerURL(for: identifier)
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
