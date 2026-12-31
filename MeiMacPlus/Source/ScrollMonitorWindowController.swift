import AppKit
import SwiftUI

/// Live view of the scroll engine's decisions — incoming wheel deltas, the
/// chosen action, and the synthetic emissions. A tuning aid for smoothing
/// feel and blacklist coverage; opened from the menu or settings.
final class ScrollMonitorWindowController: NSWindowController, NSWindowDelegate {

    private let viewModel: ScrollMonitorViewModel
    /// Refreshes the view while the window is on screen. The window outlives
    /// a close, so the timer is armed again on every present().
    private var refreshTimer: Timer?

    init(store: ScrollMonitorStore) {
        let viewModel = ScrollMonitorViewModel(store: store)
        self.viewModel = viewModel
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L("scrollmonitor.title")
        window.contentView = NSHostingView(rootView: ScrollMonitorView(viewModel: viewModel))
        window.isReleasedWhenClosed = false
        // Creating/destroying the keep-awake virtual display reconfigures
        // screens; without these the system can relocate or hide the window.
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.center()
        super.init(window: window)
        window.delegate = self
        WindowEscapeCloser.attach(to: window)
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        startRefreshing()
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func startRefreshing() {
        guard refreshTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 15.0, repeats: true) { [viewModel] _ in
            viewModel.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    func stopRefreshing() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func windowWillClose(_ notification: Notification) {
        stopRefreshing()
    }

    var isRefreshing: Bool { refreshTimer?.isValid ?? false }
}

@MainActor
private final class ScrollMonitorViewModel: ObservableObject {
    @Published private(set) var records: [ScrollMonitorStore.Record] = []
    @Published var isPaused = false

    private let store: ScrollMonitorStore
    private var startedAt: TimeInterval = CACurrentMediaTime()

    init(store: ScrollMonitorStore) {
        self.store = store
    }

    func refresh() {
        guard !isPaused else { return }
        records = store.snapshot()
    }

    func clear() {
        store.clear()
        startedAt = CACurrentMediaTime()
        records = []
    }

    /// Seconds since the monitor opened, for the relative timestamp column.
    func relativeTime(_ record: ScrollMonitorStore.Record) -> String {
        String(format: "%.2f", record.timestamp - startedAt)
    }
}

private struct ScrollMonitorView: View {
    @ObservedObject var viewModel: ScrollMonitorViewModel

    private func decisionLabel(_ decision: String) -> (String, Color) {
        switch decision {
        case "smooth": return (L("scrollmonitor.decision.smooth"), .accentColor)
        case "reverse": return (L("scrollmonitor.decision.reverse"), .orange)
        case "emit": return (L("scrollmonitor.decision.emit"), .green)
        default: return (L("scrollmonitor.decision.pass"), .secondary)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                StatusPill(
                    text: viewModel.isPaused ? L("scrollmonitor.paused") : L("scrollmonitor.live"),
                    color: viewModel.isPaused ? .orange : .teal
                )
                Text(L("scrollmonitor.hint"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button(viewModel.isPaused ? L("scrollmonitor.resume") : L("scrollmonitor.pause")) {
                    viewModel.isPaused.toggle()
                    if !viewModel.isPaused { viewModel.refresh() }
                }
                .controlSize(.small)
                Button(L("scrollmonitor.clear")) { viewModel.clear() }
                    .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            Table(viewModel.records) {
                TableColumn(L("scrollmonitor.col.time")) { record in
                    Text(viewModel.relativeTime(record))
                        .font(.system(size: 11, design: .monospaced))
                        .monospacedDigit()
                }
                TableColumn(L("scrollmonitor.col.source")) { record in
                    Text(record.source.rawValue)
                        .font(.system(size: 11))
                }
                TableColumn(L("scrollmonitor.col.delta")) { record in
                    Text("↓\(record.dy ?? 0) →\(record.dx ?? 0)")
                        .font(.system(size: 11, design: .monospaced))
                        .monospacedDigit()
                }
                TableColumn(L("scrollmonitor.col.decision")) { record in
                    let (label, color) = decisionLabel(record.decision)
                    StatusPill(text: label, color: color, showDot: false)
                }
                TableColumn(L("scrollmonitor.col.app")) { record in
                    Text(record.app ?? "—")
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
        .frame(minWidth: 520, minHeight: 340)
        .onAppear { viewModel.refresh() }
    }
}
