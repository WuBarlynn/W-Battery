import Foundation
import Observation
import WBatteryShared

@MainActor
@Observable
final class ShareInboxCoordinator {
    struct InboxBatch: Identifiable, Sendable {
        var id: UUID { manifest.batchID }
        var manifest: ShareInboxManifest
        var directory: URL
        var fileURLs: [URL]
    }

    private(set) var batches: [InboxBatch] = []

    var hasPending: Bool { !batches.isEmpty }

    func refresh() {
        guard let root = AppGroupConstants.inboxRootURL() else {
            batches = []
            return
        }
        let fileManager = FileManager.default
        guard let contents = try? fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            batches = []
            return
        }

        var discovered: [InboxBatch] = []
        for directory in contents {
            guard directory.lastPathComponent != AppGroupConstants.pendingCompanionsDirectoryName else { continue }
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                continue
            }
            guard let manifest = try? ShareInboxManifest.read(from: directory) else { continue }
            let filesDirectory = directory.appendingPathComponent(AppGroupConstants.filesDirectoryName, isDirectory: true)
            let fileURLs = (try? fileManager.contentsOfDirectory(
                at: filesDirectory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )) ?? []
            discovered.append(
                InboxBatch(
                    manifest: manifest,
                    directory: directory,
                    fileURLs: fileURLs.filter { !$0.hasDirectoryPath }
                )
            )
        }
        batches = discovered.sorted { $0.manifest.createdAt > $1.manifest.createdAt }
    }

    func batch(for id: UUID) -> InboxBatch? {
        batches.first { $0.manifest.batchID == id }
    }

    func cleanup(batchID: UUID) {
        guard let directory = AppGroupConstants.batchDirectoryURL(batchID: batchID) else { return }
        try? FileManager.default.removeItem(at: directory)
        batches.removeAll { $0.manifest.batchID == batchID }
    }
}
