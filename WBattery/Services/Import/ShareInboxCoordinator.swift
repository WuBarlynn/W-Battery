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
        let fileManager = FileManager.default
        let roots = AppGroupConstants.accessibleInboxRootURLs
        guard !roots.isEmpty else {
            batches = []
            return
        }

        var discovered: [InboxBatch] = []
        var seenBatchIDs = Set<UUID>()

        for root in roots {
            guard let contents = try? fileManager.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for directory in contents {
                guard directory.lastPathComponent != AppGroupConstants.pendingCompanionsDirectoryName else { continue }
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                    continue
                }
                guard let manifest = try? ShareInboxManifest.read(from: directory) else { continue }
                guard seenBatchIDs.insert(manifest.batchID).inserted else { continue }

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
        }
        batches = discovered.sorted { $0.manifest.createdAt > $1.manifest.createdAt }
    }

    func batch(for id: UUID) -> InboxBatch? {
        batches.first { $0.manifest.batchID == id }
    }

    func cleanup(batchID: UUID) {
        for container in AppGroupConstants.accessibleContainerURLs {
            let directory = container
                .appendingPathComponent(AppGroupConstants.sharedInboxDirectoryName, isDirectory: true)
                .appendingPathComponent(batchID.uuidString, isDirectory: true)
            try? FileManager.default.removeItem(at: directory)
        }
        batches.removeAll { $0.manifest.batchID == batchID }
    }
}
