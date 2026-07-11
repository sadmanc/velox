import AppKit
import SwiftUI

/// History UI: reverse-chronological list of dictations (cleaned text, app,
/// time, duration), click to expand raw vs cleaned, copy button per row,
/// clear-all with confirmation.
public struct HistoryWindowView: View {
    @ObservedObject var history: HistoryStore
    @State private var expandedID: UUID?
    @State private var confirmingClear = false

    public init(history: HistoryStore) {
        self.history = history
    }

    public var body: some View {
        Group {
            if history.records.isEmpty {
                emptyState
            } else {
                List(history.records) { record in
                    row(record)
                }
                .listStyle(.inset)
            }
        }
        .frame(minWidth: 440, minHeight: 320)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button("Clear All") { confirmingClear = true }
                    .disabled(history.records.isEmpty)
            }
        }
        .confirmationDialog(
            "Clear all dictation history?", isPresented: $confirmingClear
        ) {
            Button("Clear All", role: .destructive) { history.clear() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("No dictations yet")
                .font(.headline)
            Text("Hold fn and talk — your dictations land here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ record: DictationRecord) -> some View {
        let expanded = expandedID == record.id
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(record.cleanedText)
                    .lineLimit(expanded ? nil : 3)
                    .textSelection(.enabled)
                Spacer(minLength: 8)
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(record.cleanedText, forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help("Copy")
            }

            if expanded, record.rawText != record.cleanedText {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Raw transcript")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text(record.rawText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                .padding(.top, 2)
            }

            HStack(spacing: 6) {
                if let appName = record.appName {
                    Text(appName)
                }
                Text(record.date, format: .relative(presentation: .named))
                Text(String(format: "%.1fs", record.durationSeconds))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.15)) {
                expandedID = expanded ? nil : record.id
            }
        }
    }
}

// MARK: - Presenter

@MainActor
public enum HistoryWindowPresenter {
    private static var window: NSWindow?
    private static var delegate: HistoryWindowDelegate?

    public static func show(history: HistoryStore) {
        NSApp.activate(ignoringOtherApps: true)

        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }

        let hosting = NSHostingController(rootView: HistoryWindowView(history: history))
        let newWindow = NSWindow(contentViewController: hosting)
        newWindow.title = "Velox History"
        newWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        newWindow.setContentSize(NSSize(width: 480, height: 420))
        newWindow.isReleasedWhenClosed = false
        newWindow.center()

        let windowDelegate = HistoryWindowDelegate {
            HistoryWindowPresenter.window = nil
            HistoryWindowPresenter.delegate = nil
        }
        newWindow.delegate = windowDelegate
        delegate = windowDelegate

        window = newWindow
        newWindow.makeKeyAndOrderFront(nil)
    }
}

@MainActor
private final class HistoryWindowDelegate: NSObject, NSWindowDelegate {
    private let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
