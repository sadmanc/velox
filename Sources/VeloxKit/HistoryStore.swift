import Foundation

/// Append-only JSON store of past dictations at
/// VeloxPaths.appSupport/history.json. Newest first in `records`.
@MainActor
public final class HistoryStore: ObservableObject {
    @Published public private(set) var records: [DictationRecord] = []

    /// Max number of records retained. Older records beyond this are dropped.
    public static let capacity = 500

    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    /// Loads existing history from disk (missing file = empty).
    public init(fileURL: URL? = nil) {
        let resolvedURL = fileURL ?? VeloxPaths.appSupport.appendingPathComponent("history.json")
        self.fileURL = resolvedURL

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        self.records = Self.load(from: resolvedURL, decoder: decoder)
    }

    /// Prepends `record` (newest first), caps at `capacity`, and saves to disk.
    public func append(_ record: DictationRecord) {
        records.insert(record, at: 0)
        if records.count > Self.capacity {
            records.removeLast(records.count - Self.capacity)
        }
        save()
    }

    public func delete(_ id: UUID) {
        records.removeAll { $0.id == id }
        save()
    }

    public func clear() {
        records = []
        save()
    }

    // MARK: - Disk I/O

    private static func load(from url: URL, decoder: JSONDecoder) -> [DictationRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let decoded = try? decoder.decode([DictationRecord].self, from: data) else { return [] }
        return decoded
    }

    /// Writes `records` atomically (temp file + replace) so a crash or
    /// concurrent read never observes a partially-written file.
    private func save() {
        let directory = fileURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try encoder.encode(records)
            let tempURL = directory.appendingPathComponent(".\(fileURL.lastPathComponent).\(UUID().uuidString).tmp")
            try data.write(to: tempURL, options: .atomic)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                _ = try FileManager.default.replaceItemAt(fileURL, withItemAt: tempURL)
            } else {
                try FileManager.default.moveItem(at: tempURL, to: fileURL)
            }
        } catch {
            // Persistence failures never crash Velox — history is
            // best-effort convenience, not a source of truth.
        }
    }
}
