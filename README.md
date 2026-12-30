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

## 企业签名与 App Group（分享导入）

系统分享扩展依赖 App Group 把文件写入共享容器。**App Group 由代码签名 entitlements 与描述文件共同授予**，而 Release 产物是未签名 IPA，因此重新签名时必须满足：

1. 在企业开发者账号 → Identifiers → App Groups 注册 `group.com.wubarlynn.wbattery`（或改成自己的 Group）。
2. 为 `com.wubarlynn.wbattery` 与 `com.wubarlynn.wbattery.ShareExtension` 两个 **显式 App ID** 启用该 App Group（通配符 App ID 不支持 App Group）。
3. 用同一个 Team 为两个 App ID 重新生成描述文件。
4. 重新签名时，主 App 和 `PlugIns/WBatteryShareExtension.appex` 必须各自使用对应描述文件，并保留 entitlements。

签名后核验：

```bash
codesign -d --entitlements :- Payload/WBattery.app
codesign -d --entitlements :- Payload/WBattery.app/PlugIns/WBatteryShareExtension.appex
security cms -D -i Payload/WBattery.app/embedded.mobileprovision \
  | plutil -extract Entitlements.com.apple.security.application-groups xml1 -o - -
```

两者都应包含 `group.com.wubarlynn.wbattery`。若使用自有 Group，可用构建变量覆盖，无需改代码：

```bash
xcodebuild -project WBattery.xcodeproj -scheme WBattery \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  APP_GROUP_ID=group.yourcompany.wbattery \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
```

1.0.4 起，App 与扩展会在运行期读取签名实际授予的 App Groups，并自动使用其中可用的容器；如果企业签名注入的 Group 与工程默认值不同，无需改代码即可生效。

无法启用 App Group 时，App 仍可正常导入：使用「选择文件导入」，或在「文件」App 中对 `.sqlite` / `.ips` 选择「用 W Battery 打开」；只有系统分享扩展需要 App Group。

### 导入失败排查（1.0.2+）

1. **兼容模式导入**：导入与档案 →「兼容模式导入（复制文件）」。该方式由系统把文件复制进 App 沙盒，绕过 security-scoped 权限，适合企业签名或受限文件提供方。
2. **覆盖重复记录**：同一文件重复导入时，1.0.6 起会自动切换为覆盖模式，「确认导入」不再置灰；写入按「设备 + 日期」刷新旧记录，不会重复累加。也可在预览页手动开关「覆盖重复记录」。
3. **诊断导出**：预览页「复制/分享导入诊断」或底部「导入诊断」卡片可导出 Bundle ID、App Group 容器状态、逐文件状态与错误原因。
4. **外部打开**：在「文件」App 中对 `.sqlite` / `.ips` 选择「用 W Battery 打开」，同样不依赖 App Group。
5. **企业签名自检**：确认主 App 与 `WBatteryShareExtension.appex` 均使用含 App Group 的描述文件重新签名；否则只有系统分享不可用，App 内导入仍应正常。
6. **分享收件箱**：1.0.6 起，冷启动经分享链接进入时会先刷新收件箱再查找批次；批次解析进暂存区后立即清理，不会每次启动重复弹出同一批次。
7. **1.0.7 入口重构**：导入预览改为页面内联，文件选择器由 UIKit 直接呈现，不再依赖 SwiftUI 的 fileImporter 与 sheet；分享扩展在 iOS 26/27 上改用响应链打开主 App。若系统分享仍无反应，通常是重签工具没有给 .appex 设置 CS_EXECSEG_MAIN_BINARY，此时请改用「文件」App 的「用 W Battery 打开」或 App 内「选择文件导入」。
8. **1.0.8 容量目录**：内置 iPhone 8 至 iPhone 17 / Air 与主流 Apple Watch 的额定容量表。原生 Analytics 日志导入时按 hardware identifier 自动补全机型与设计容量；历史记录启动时自动回填，缺失时用日志里的 MaximumCapacityPercent 反推。导入页「设备档案 → 调整」也可手动选择机型。

## 数据与隐私

- 不发起任何网络请求，不上传任何数据
- 导入时先在临时副本上执行 `PRAGMA wal_checkpoint(TRUNCATE)`，绝不修改原始文件
- 只提取电池与续航相关事件，丢弃崩溃、基带等无关日志
- 不落盘 `incident_id`

## English

W Battery is an original, fully offline battery analytics app for iPhone and Apple Watch, built with SwiftUI, SwiftData, Swift Charts and iOS 26 Liquid Glass. It migrates legacy `BatteryData.sqlite` databases (13 tables, WAL-safe) and parses native `Analytics-*.ips.ca.synced` logs via a two-phase, deduplicated batch importer. All parsing and algorithms run on-device; there are zero network requests.

Build with Xcode 26 (iOS 26 SDK), run `swift test --package-path WBatteryShared` for the algorithm suite, and push a `v*` tag to publish an unsigned IPA via GitHub Actions.