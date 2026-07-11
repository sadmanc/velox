import Foundation

/// Append-only JSON store of past dictations at
/// VeloxPaths.appSupport/history.json. Newest first in `records`.
@MainActor
public final class HistoryStore: ObservableObject {
    @Published public private(set) var records: [DictationRecord] = []

    /// Loads existing history from disk (missing file = empty).
    public init(fileURL: URL? = nil) {
        fatalError("unimplemented stub")
    }

    public func append(_ record: DictationRecord) {
        fatalError("unimplemented stub")
    }

    public func delete(_ id: UUID) {
        fatalError("unimplemented stub")
    }

    public func clear() {
        fatalError("unimplemented stub")
    }
}
