import Foundation
import CoreFoundation
#if canImport(Darwin)
import Darwin
#endif

/// 读取当前进程签名中实际授予的 App Groups。
///
/// 企业签名工具常用描述文件里的 entitlements 替换工程内的 Group，
/// 此时硬编码的 Group 会不可用；运行时读取签名授权可以自动适配。
/// SecTask API 未在 iOS 公开头文件中，但系统运行时始终存在，通过 dlsym 动态调用。
public enum AppGroupEntitlementReader {
    private typealias CreateTaskFunction = @convention(c) (CFAllocator?) -> CFTypeRef?
    private typealias CopyEntitlementFunction = @convention(c) (
        CFTypeRef?,
        CFString,
        UnsafeMutablePointer<Unmanaged<CFError>?>?
    ) -> CFTypeRef?

    private static var defaultHandle: UnsafeMutableRawPointer? {
        UnsafeMutableRawPointer(bitPattern: -2)
    }

    public static var isAvailable: Bool {
        #if canImport(Darwin)
        return dlsym(defaultHandle, "SecTaskCreateFromSelf") != nil
            && dlsym(defaultHandle, "SecTaskCopyValueForEntitlement") != nil
        #else
        return false
        #endif
    }

    public static func grantedAppGroups() -> [String] {
        #if canImport(Darwin)
        guard let createSymbol = dlsym(defaultHandle, "SecTaskCreateFromSelf"),
              let copySymbol = dlsym(defaultHandle, "SecTaskCopyValueForEntitlement") else {
            return []
        }
        let createTask = unsafeBitCast(createSymbol, to: CreateTaskFunction.self)
        let copyEntitlement = unsafeBitCast(copySymbol, to: CopyEntitlementFunction.self)

        guard let task = createTask(nil) else { return [] }
        guard let value = copyEntitlement(task, "com.apple.security.application-groups" as CFString, nil) else {
            return []
        }
        return (value as? [String]) ?? []
        #else
        return []
        #endif
    }
}
