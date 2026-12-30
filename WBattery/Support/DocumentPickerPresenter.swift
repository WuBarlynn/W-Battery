import UIKit
import UniformTypeIdentifiers

/// 直接用 UIKit 呈现文件选择器，不再经过 SwiftUI 的 fileImporter / sheet。
/// 企业签名或系统呈现繁忙时，SwiftUI 的文件选择器可能不出现或让绑定卡死，
/// UIKit 直接找到当前最顶层的控制器呈现，稳定性更高。
/// asCopy = true 让系统先把文件复制进 App 沙盒，不依赖 security-scoped 权限。
@MainActor
final class DocumentPickerPresenter: NSObject, UIDocumentPickerDelegate {
    static let shared = DocumentPickerPresenter()

    private var onPick: (([URL]) -> Void)?

    func present(onPick: @escaping ([URL]) -> Void) {
        guard let root = Self.topViewController() else {
            onPick([])
            return
        }
        self.onPick = onPick
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.allowsMultipleSelection = true
        picker.shouldShowFileExtensions = true
        picker.delegate = self
        root.present(picker, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        guard let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first,
              var top = window.rootViewController else {
            return nil
        }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let callback = onPick
        onPick = nil
        callback?(urls)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        let callback = onPick
        onPick = nil
        callback?([])
    }
}
