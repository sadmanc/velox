import SwiftUI

/// History UI: reverse-chronological list of dictations (cleaned text, app,
/// time, duration), click to expand raw vs cleaned, copy button per row,
/// clear-all with confirmation.
public struct HistoryWindowView: View {
    @ObservedObject var history: HistoryStore

    public init(history: HistoryStore) {
        self.history = history
    }

    public var body: some View {
        Text("unimplemented stub")
    }
}

@MainActor
public enum HistoryWindowPresenter {
    public static func show(history: HistoryStore) {
        fatalError("unimplemented stub")
    }
}
