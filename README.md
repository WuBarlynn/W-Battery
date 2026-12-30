# W Battery

> 原创 iPhone / Apple Watch 电池健康与能耗分析 App · iOS 26+
> Original battery health & endurance analytics for iPhone and Apple Watch.

W Battery 是一款**完全离线**的双端电池分析工具：原生 SwiftUI + SwiftData + Swift Charts + iOS 26 Liquid Glass，支持迁移第三方 `BatteryData.sqlite` 历史数据，也能直接解析系统「分析数据」中的 `Analytics-*.ips.ca.synced` 日志。

- 零网络请求，所有解析与算法在设备本地完成
- iPhone 与 Apple Watch 双端统一视图
- 温度感知 FCC 异常检测 + 30 日 Median/MAD 双轨稳定性算法
- 两阶段批量导入（预解析 → 预览确认 → 事务写入）与跨源去重

## 截图

| 总览 | 趋势 |
| --- | --- |
| ![Overview](docs/screenshots/overview.png) | ![Trends](docs/screenshots/trends.png) |

| 续航 | 导入与档案 |
| --- | --- |
| ![Endurance](docs/screenshots/endurance.png) | ![Import Hub](docs/screenshots/import-hub.png) |

## 功能地图

| Tab | 能力 |
| --- | --- |
| 总览 | 核心健康度、双轨稳定性、电芯指标网格、观察基线、数据中断横幅 |
| 趋势 | NCC / AppleRawMax / Qmax 多轨趋势、FCC 极值包络与真实波动带、温度与循环、Theil-Sen 寿命预测、健康度快照、记录明细 |
| 续航 | 续航评分与原因拆解、24 小时结构、亮屏趋势、7 维功耗指数、网络与充电策略、应用分类、Watch 96 段活跃与充电、充电功率、卡顿追踪 |
| 导入与档案 | 文件多选导入、旧库迁移、系统分享收件箱、两阶段批量导入、批次历史、设备档案、文件色标、JSON/CSV 导出 |

## 技术栈

- iOS 26.0+ / Swift 6 / Xcode 26+
- SwiftUI、SwiftData、Swift Charts、Liquid Glass（`.buttonStyle(.glass)`、`.glassEffect`、`GlassEffectContainer`）
- 系统 `SQLite3` C 库（零第三方依赖）、CryptoKit 流式 MD5 + SHA-256
- 共享 Swift Package：`WBatteryShared`（DTO、解析器、算法、哈希、App Group 协议）
- 三年 Target：`WBattery`、`WBatteryShareExtension`、`WBatteryTests`

## 目录结构

```text
WBattery/
├── WBatteryShared/                  # 共享 Package（解析 / 算法 / 协议）
│   ├── Sources/WBatteryShared/{Support,Model,Import,Analytics}
│   └── Tests/WBatterySharedTests    # 27 个 Swift Testing 用例
├── WBattery/                        # 主 App
│   ├── App/                         # @main、4-Tab 根容器
│   ├── DesignSystem/                # 语义色、PulseCard、Liquid Glass 封装
│   ├── Models/                      # SwiftData @Model（13 张旧表 + 导入审计）
│   ├── Services/Import/             # 批量导入引擎、收件箱、模型写入
│   ├── Features/{Overview,Trends,Endurance,ImportHub}
│   └── Support/                     # AppState、演示数据（DEBUG）
├── WBatteryShareExtension/          # 系统分享扩展（仅流式拷贝 + manifest）
├── WBatteryTests/                   # App 级集成测试
├── project.yml                      # XcodeGen 工程描述
└── .github/workflows/release.yml    # CI 测试 + 未签名 IPA 发布
```

## 构建

要求：macOS + Xcode 26（iOS 26 SDK）。工程文件已生成并提交，可直接打开；修改 `project.yml` 后可用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 重新生成：

```bash
xcodegen generate
open WBattery.xcodeproj
```

命令行构建（模拟器）：

```bash
xcodebuild -project WBattery.xcodeproj -scheme WBattery \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO build
```

未签名真机 Release 构建：

```bash
xcodebuild -project WBattery.xcodeproj -scheme WBattery \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -derivedDataPath build build
```

## 测试

```bash
# 共享算法/解析层（macOS 直接运行，无需模拟器）
swift test --package-path WBatteryShared

# App 级 SwiftData 与导入管线（需要 iOS 模拟器运行时）
xcodebuild test -project WBattery.xcodeproj -scheme WBattery \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO
```

覆盖要点：Unix 秒 / ISO-8601 混合时间、WAL checkpoint 与 13 表映射、温度 0.1 °C 与电流正负号、未知列兜底、缺失 WAL 降级、`.ips` 会话文件跳过、Watch 设备识别（不依赖 `hardware_identifier`）、低温 FCC 异常、双轨稳定分、7 天数据中断、跨源 MD5/SHA-256 去重。

## 发布

```bash
git tag v1.0.0
git push origin v1.0.0
```

GitHub Actions 在 `macos-26` 上运行测试、构建 **未签名 IPA**、打包 `.app` 与 dSYM，并创建 GitHub Release。未签名 IPA 需通过 AltStore / Sideloadly 等工具侧载，或使用自己的证书重签。

## 数据与隐私

- 不发起任何网络请求，不上传任何数据
- 导入时先在临时副本上执行 `PRAGMA wal_checkpoint(TRUNCATE)`，绝不修改原始文件
- 只提取电池与续航相关事件，丢弃崩溃、基带等无关日志
- 不落盘 `incident_id`

## English

W Battery is an original, fully offline battery analytics app for iPhone and Apple Watch, built with SwiftUI, SwiftData, Swift Charts and iOS 26 Liquid Glass. It migrates legacy `BatteryData.sqlite` databases (13 tables, WAL-safe) and parses native `Analytics-*.ips.ca.synced` logs via a two-phase, deduplicated batch importer. All parsing and algorithms run on-device; there are zero network requests.

Build with Xcode 26 (iOS 26 SDK), run `swift test --package-path WBatteryShared` for the algorithm suite, and push a `v*` tag to publish an unsigned IPA via GitHub Actions.
