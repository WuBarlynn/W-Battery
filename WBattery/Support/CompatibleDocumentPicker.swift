import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 兼容模式文件选择器：使用 asCopy 让系统把文件复制到 App 沙盒，
/// 不依赖 security-scoped 权限，适合企业签名/受限文件提供方场景。
struct CompatibleDocumentPicker: UIViewControllerRepresentable {
    var contentTypes: [UTType] = [
        .wbatterySQLite,
        .wbatteryIPSSynced,
        .database,
        .plainText,
        .json,
        .data
    ]
    var onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.allowsMultipleSelection = true
        picker.shouldShowFileExtensions = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: ([URL]) -> Void

        init(onPick: @escaping ([URL]) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick([])
        }
    }
}
