import UIKit
import UniformTypeIdentifiers
import WBatteryShared

/// 系统分享扩展：只做流式文件拷贝 + manifest 写入，不初始化 SwiftData、不解析 JSON，
/// 确保常驻内存 < 30 MB。
final class ShareViewController: UIViewController {
    private let batchID = UUID()
    private let cardView = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let openButton = UIButton(type: .system)

    private var receivedCount = 0
    private var failedCount = 0
    private var filesDirectory: URL?

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
        Task { await receiveAttachments() }
    }

    private func configureUI() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.18)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.layer.cornerRadius = 24
        cardView.layer.cornerCurve = .continuous
        cardView.clipsToBounds = true
        view.addSubview(cardView)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardView.contentView.addSubview(stack)

        titleLabel.text = "W Battery"
        titleLabel.font = .systemFont(ofSize: 19, weight: .bold)
        titleLabel.textAlignment = .center

        detailLabel.text = "正在接收文件…"
        detailLabel.font = .systemFont(ofSize: 13, weight: .regular)
        detailLabel.textColor = .secondaryLabel
        detailLabel.numberOfLines = 3
        detailLabel.textAlignment = .center

        spinner.startAnimating()

        openButton.setTitle("打开 W Battery 继续", for: .normal)
        openButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        openButton.addTarget(self, action: #selector(openApp), for: .touchUpInside)
        openButton.isHidden = true

        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(spinner)
        stack.addArrangedSubview(detailLabel)
        stack.addArrangedSubview(openButton)

        NSLayoutConstraint.activate([
            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: 320),
            stack.leadingAnchor.constraint(equalTo: cardView.contentView.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: cardView.contentView.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: cardView.contentView.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: cardView.contentView.bottomAnchor, constant: -20)
        ])
    }

    private func receiveAttachments() async {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            await finish(message: "没有收到文件")
            return
        }

        // 先落到扩展自己的临时目录，再分发到所有可访问的 App Group 容器，
        // 避免主 App 与扩展因选中不同 Group 而互相看不到。
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("wbattery-share-\(batchID.uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            await finish(message: "创建临时目录失败")
            return
        }
        filesDirectory = directory

        var entries: [ShareInboxFileEntry] = []
        for item in items {
            for provider in item.attachments ?? [] {
                if let entry = await copy(provider: provider, into: directory) {
                    entries.append(entry)
                    receivedCount += 1
                } else {
                    failedCount += 1
                }
            }
        }

        if entries.isEmpty {
            await finish(message: "未能读取所选文件，请改用「文件」App 分享")
            return
        }

        let roots = AppGroupConstants.accessibleInboxRootURLs
        guard !roots.isEmpty else {
            await presentExportPicker(urls: entries.map { directory.appendingPathComponent($0.fileName) })
            return
        }

        let manifest = ShareInboxManifest(
            batchID: batchID,
            createdAt: Date(),
            sourceApp: "shareExtension",
            files: entries
        )

        var writtenRoots = 0
        for root in roots {
            let batchDirectory = root.appendingPathComponent(batchID.uuidString, isDirectory: true)
            let filesDirectory = batchDirectory.appendingPathComponent(AppGroupConstants.filesDirectoryName, isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: filesDirectory, withIntermediateDirectories: true)
                for entry in entries {
                    let source = directory.appendingPathComponent(entry.fileName)
                    let destination = filesDirectory.appendingPathComponent(entry.fileName)
                    if FileManager.default.fileExists(atPath: destination.path) {
                        try? FileManager.default.removeItem(at: destination)
                    }
                    try FileManager.default.copyItem(at: source, to: destination)
                }
                try manifest.write(to: batchDirectory)
                writtenRoots += 1
            } catch {
                continue
            }
        }

        guard writtenRoots > 0 else {
            await presentExportPicker(urls: entries.map { directory.appendingPathComponent($0.fileName) })
            return
        }

        await MainActor.run {
            spinner.stopAnimating()
            titleLabel.text = "已接收 \(entries.count) 个文件"
            detailLabel.text = "正在交由 W Battery 解析电池数据"
            openButton.isHidden = false
        }

        if let url = AppGroupConstants.importURL(batchID: batchID) {
            openContainingApp(url)
            detailLabel.text = "已存入收件箱，正在打开 W Battery"
            try? await Task.sleep(for: .seconds(1.2))
            extensionContext?.completeRequest(returningItems: nil)
        } else {
            await finish(message: "已存入收件箱，请打开 W Battery 完成导入")
        }
    }

    /// App Group 不可用时，把接收到的文件交给系统「存储到文件」，随后用 App 内兼容模式导入。
    private func presentExportPicker(urls: [URL]) async {
        await MainActor.run {
            spinner.stopAnimating()
            titleLabel.text = "当前签名未启用 App Group"
            detailLabel.text = "点「存储到文件」保存后，打开 W Battery → 导入与档案 → 兼容模式导入。"
            openButton.isHidden = true
            guard !urls.isEmpty else {
                extensionContext?.completeRequest(returningItems: nil)
                return
            }
            let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
            picker.delegate = self
            present(picker, animated: true)
        }
    }

    @objc private func openApp() {
        guard let url = AppGroupConstants.importURL(batchID: batchID) else { return }
        openContainingApp(url)
    }

    /// iOS 26/27 上 extensionContext.open 在分享扩展里会被拒绝（返回 false），
    /// 改为沿响应链拿到 UIApplication 直接 open，才能把用户带回主 App。
    private func openContainingApp(_ url: URL) {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return
            }
            responder = current.next
        }
        extensionContext?.open(url, completionHandler: nil)
    }

    private func copy(provider: NSItemProvider, into directory: URL) async -> ShareInboxFileEntry? {
        let typeIdentifier: String
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            typeIdentifier = UTType.fileURL.identifier
        } else if provider.hasItemConformingToTypeIdentifier(UTType.data.identifier) {
            typeIdentifier = UTType.data.identifier
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            typeIdentifier = UTType.plainText.identifier
        } else {
            return nil
        }

        return await withCheckedContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
                guard let url else {
                    continuation.resume(returning: nil)
                    return
                }
                let fileName = url.lastPathComponent.isEmpty ? "shared-\(UUID().uuidString).data" : url.lastPathComponent
                let destination = directory.appendingPathComponent(fileName)
                do {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        try FileManager.default.removeItem(at: destination)
                    }
                    try FileManager.default.copyItem(at: url, to: destination)
                    let attributes = try? FileManager.default.attributesOfItem(atPath: destination.path)
                    let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
                    continuation.resume(returning: ShareInboxFileEntry(fileName: fileName, sizeBytes: size))
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func finish(message: String) async {
        await MainActor.run {
            spinner.stopAnimating()
            titleLabel.text = "W Battery"
            detailLabel.text = message
            openButton.isHidden = receivedCount == 0
        }
        try? await Task.sleep(for: .seconds(1.4))
        extensionContext?.completeRequest(returningItems: nil)
    }
}

extension ShareViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        extensionContext?.completeRequest(returningItems: nil)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        extensionContext?.completeRequest(returningItems: nil)
    }
}
