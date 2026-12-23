import Foundation

/// Notices when the status line script has saved new limits, and reads that one small file again.
@MainActor
final class ClaudeLimitsWatcher {
    /// Claude Code can update its status line several times a second.
    private static let delay: Duration = .milliseconds(500)

    private let file: URL
    private let onChange: (ClaudeLimits) -> Void
    private var modified: Date?
    private var reading: Task<Void, Never>?
    private let folder: any DispatchSourceFileSystemObject

    /// Nil when the folder of the file cannot be watched.
    init?(_ file: URL, onChange: @escaping (ClaudeLimits) -> Void) {
        // Saving replaces the file, so it is the folder that stays the same.
        let folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        self.file = file
        self.onChange = onChange
        self.folder = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        modified = modificationDate
        self.folder.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.folderChanged() } }
        self.folder.setCancelHandler { close(descriptor) }
        self.folder.activate()
    }

    deinit { folder.cancel() }

    private func folderChanged() {
        guard reading == nil else { return }
        reading = Task {
            try? await Task.sleep(for: Self.delay)
            reading = nil
            let date = modificationDate
            guard date != modified else { return }
            modified = date
            if let limits = ClaudeLimits(in: file) { onChange(limits) }
        }
    }

    private var modificationDate: Date? {
        try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date
    }
}
