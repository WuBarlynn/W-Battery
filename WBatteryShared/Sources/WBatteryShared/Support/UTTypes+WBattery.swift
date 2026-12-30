import UniformTypeIdentifiers

public extension UTType {
    /// Analytics-*.ips.ca.synced 原生分析日志
    static let wbatteryIPSSynced = UTType(
        exportedAs: "com.wubarlynn.wbattery.ips-synced",
        conformingTo: .plainText
    )

    /// 第三方 BatteryData.sqlite 数据库
    static let wbatterySQLite = UTType(
        exportedAs: "com.wubarlynn.wbattery.sqlite",
        conformingTo: .database
    )

    static let wbatterySQLiteWAL = UTType(
        exportedAs: "com.wubarlynn.wbattery.sqlite-wal",
        conformingTo: .data
    )

    static let wbatterySQLiteSHM = UTType(
        exportedAs: "com.wubarlynn.wbattery.sqlite-shm",
        conformingTo: .data
    )
}
