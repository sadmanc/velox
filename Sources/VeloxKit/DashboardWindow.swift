import AppKit
import SwiftUI

// The main Velox window: sidebar dashboard (Home / History / Dictionary /
// Settings). Velox stays a menu-bar agent while this is closed; opening it
// promotes the app to a regular Dock app, closing it demotes back.

public enum DashboardTab: String, CaseIterable, Identifiable {
    case home
    case history
    case dictionary
    case settings

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .history: return "History"
        case .dictionary: return "Dictionary"
        case .settings: return "Settings"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .history: return "clock.arrow.circlepath"
        case .dictionary: return "character.book.closed.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

@MainActor
public final class DashboardModel: ObservableObject {
    @Published public var selectedTab: DashboardTab

    public init(selectedTab: DashboardTab = .home) {
        self.selectedTab = selectedTab
    }
}

// MARK: - Presenter

@MainActor
public enum DashboardPresenter {
    private static var window: NSWindow?
    private static var windowDelegate: DashboardWindowDelegate?
    private static var model: DashboardModel?

    public static func show(
        tab: DashboardTab = .home, settings: SettingsStore, history: HistoryStore
    ) {
        // Full-app moment: give Velox a Dock presence while the window lives.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        if let window, let model {
            model.selectedTab = tab
            window.makeKeyAndOrderFront(nil)
            return
        }

        let model = DashboardModel(selectedTab: tab)
        let hosting = NSHostingController(
            rootView: DashboardView(model: model, settings: settings, history: history))
        let newWindow = NSWindow(contentViewController: hosting)
        newWindow.title = "Velox"
        newWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        newWindow.titlebarAppearsTransparent = true
        newWindow.setContentSize(NSSize(width: 820, height: 560))
        newWindow.minSize = NSSize(width: 680, height: 460)
        newWindow.isReleasedWhenClosed = false
        newWindow.center()

        let delegate = DashboardWindowDelegate {
            DashboardPresenter.window = nil
            DashboardPresenter.windowDelegate = nil
            DashboardPresenter.model = nil
            // Back to a pure menu-bar agent.
            NSApp.setActivationPolicy(.accessory)
        }
        newWindow.delegate = delegate
        windowDelegate = delegate
        self.model = model

        window = newWindow
        newWindow.makeKeyAndOrderFront(nil)
    }
}

@MainActor
private final class DashboardWindowDelegate: NSObject, NSWindowDelegate {
    private let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}

// MARK: - Root view

struct DashboardView: View {
    @ObservedObject var model: DashboardModel
    @ObservedObject var settings: SettingsStore
    @ObservedObject var history: HistoryStore

    var body: some View {
        NavigationSplitView {
            List(DashboardTab.allCases, selection: $model.selectedTab) { tab in
                Label(tab.title, systemImage: tab.icon)
                    .tag(tab)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 220)
        } detail: {
            switch model.selectedTab {
            case .home:
                HomeView(settings: settings, history: history) { tab in
                    model.selectedTab = tab
                }
            case .history:
                HistoryWindowView(history: history)
            case .dictionary:
                DictionaryView(settings: settings)
            case .settings:
                SettingsWindowView(settings: settings)
            }
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var history: HistoryStore
    var navigate: (DashboardTab) -> Void

    private var totalWords: Int {
        history.records.reduce(0) { $0 + $1.cleanedText.split(whereSeparator: \.isWhitespace).count }
    }

    private var thisWeekCount: Int {
        let weekAgo = Date().addingTimeInterval(-7 * 24 * 3600)
        return history.records.prefix(while: { $0.date > weekAgo }).count
    }

    /// Speaking ≈150 wpm vs typing ≈40 wpm.
    private var minutesSaved: Int {
        let words = Double(totalWords)
        return max(0, Int(words / 40 - words / 150))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Velox")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("Hold \(settings.trigger.displayName) anywhere and talk. Release to paste.")
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)

                HStack(spacing: 12) {
                    statTile(
                        value: "\(history.records.count)", label: "Dictations",
                        symbol: "waveform")
                    statTile(
                        value: "\(totalWords)", label: "Words spoken",
                        symbol: "text.word.spacing")
                    statTile(
                        value: "\(thisWeekCount)", label: "This week",
                        symbol: "calendar")
                    statTile(
                        value: "\(minutesSaved) min", label: "Typing saved",
                        symbol: "hare.fill")
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Recent dictations")
                            .font(.headline)
                        Spacer()
                        Button("See all") { navigate(.history) }
                            .buttonStyle(.link)
                    }
                    if history.records.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "mic.badge.plus")
                                .foregroundStyle(.secondary)
                            Text("Nothing yet — hold \(settings.trigger.displayName) and say something.")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                        .background(
                            RoundedRectangle(cornerRadius: 10).fill(.quaternary.opacity(0.5)))
                    } else {
                        ForEach(history.records.prefix(4)) { record in
                            recentRow(record)
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private func statTile(value: String, label: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.tint)
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.5)))
    }

    private func recentRow(_ record: DictationRecord) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(record.cleanedText)
                .lineLimit(2)
            HStack(spacing: 6) {
                if let app = record.appName { Text(app) }
                Text(record.date, format: .relative(presentation: .named))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(.quaternary.opacity(0.5)))
    }
}

// MARK: - Dictionary

struct DictionaryView: View {
    @ObservedObject var settings: SettingsStore
    @State private var newTerm = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Dictionary")
                    .font(.title2.bold())
                Text(
                    "Exact spellings Velox should always use. Anything that sounds "
                        + "close in a dictation gets corrected to these — course codes, "
                        + "names, product names.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                TextField("Add a term (e.g. CSCA48)", text: $newTerm)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(newTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if settings.customVocabulary.isEmpty {
                Text("No terms yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 150), spacing: 8)],
                        alignment: .leading, spacing: 8
                    ) {
                        ForEach(settings.customVocabulary, id: \.self) { term in
                            HStack(spacing: 6) {
                                Text(term)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Button {
                                    settings.customVocabulary.removeAll { $0 == term }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(.quaternary.opacity(0.6)))
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: 640, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func add() {
        let trimmed = newTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !settings.customVocabulary.contains(where: {
            $0.caseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            settings.customVocabulary.append(trimmed)
        }
        newTerm = ""
    }
}
