import AppKit
import SwiftUI

/// Modern macOS sidebar-based Settings window (840×580 resizable).
///
/// Keeps `isReleasedWhenClosed = false`, `collectionBehavior`, and
/// `WindowEscapeCloser` so reopening and Keep-Awake display transitions
/// never drop or break the window.
final class SettingsWindowController: NSWindowController, NSWindowDelegate {

    private let router = SettingsRouter()

    init() {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: UIMetrics.windowDefaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = L("settings.title")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.contentView = NSHostingView(rootView: SettingsView(router: router))
        window.isReleasedWhenClosed = false
        window.minSize = UIMetrics.windowMinSize
        // Creating/destroying the keep-awake virtual display reconfigures
        // screens; without these the system can relocate or hide the window.
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        super.init(window: window)
        window.delegate = self
        window.center()
        WindowEscapeCloser.attach(to: window)
    }

    required init?(coder: NSCoder) { nil }

    func present(section: SettingsSection? = nil) {
        if let section {
            router.selected = section
        }
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

final class SettingsRouter: ObservableObject {
    @Published var selected: SettingsSection = .overview
}

struct SettingsView: View {
    @ObservedObject var router: SettingsRouter
    @ObservedObject private var settings = AppSettings.shared
    @State private var trusted = CmdQInterceptor.isProcessTrusted()

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                // Keep interactive detail controls strictly below the
                // transparent fullSizeContentView titlebar drag region so
                // top-row toggles and buttons always receive clicks.
                Color.clear
                    .frame(height: 32)
                detailPane
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: UIMetrics.windowMinSize.width, minHeight: UIMetrics.windowMinSize.height)
        .onAppear {
            trusted = CmdQInterceptor.isProcessTrusted()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Reserve space for transparent traffic-light titlebar
            Spacer().frame(height: 36)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    navButton(.overview)

                    VStack(alignment: .leading, spacing: 3) {
                        sidebarGroupHeader(L("settings.sidebar.core"))
                        navButton(.holdToQuit, statusColor: settings.enabled ? .green : nil)
                        navButton(.keepAwake, statusColor: settings.keepAwakeOnLidClose ? .orange : nil)
                        navButton(.scroll, statusColor: settings.scrollEnabled ? .green : nil)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        sidebarGroupHeader(L("settings.sidebar.automation"))
                        navButton(.script, statusColor: settings.scriptEnabled ? .green : nil)
                        navButton(.spoons, badgeCount: settings.spoonsEnabled.count)
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 8)

            accessibilityFooter
        }
        .frame(width: UIMetrics.sidebarWidth)
        .background(.ultraThinMaterial)
    }

    private func sidebarGroupHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 10)
            .padding(.bottom, 2)
    }

    private func navButton(
        _ section: SettingsSection,
        statusColor: Color? = nil,
        badgeCount: Int? = nil
    ) -> some View {
        let isSelected = router.selected == section
        return Button {
            router.selected = section
        } label: {
            HStack(spacing: 9) {
                CapabilityIconBadge(
                    systemName: section.icon,
                    tint: section.tint,
                    size: 22,
                    filled: isSelected
                )
                Text(section.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                Spacer(minLength: 4)
                if let badgeCount, badgeCount > 0 {
                    Text("\(badgeCount)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                } else if let statusColor {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.13) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private var accessibilityFooter: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.5)
            HStack(spacing: 8) {
                Circle()
                    .fill(trusted ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 1) {
                    Text(trusted ? L("settings.behavior.ax.ok") : L("settings.behavior.ax.no"))
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                    Text(appVersionLabel)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if !trusted {
                    Button(L("settings.behavior.ax.grant")) {
                        (NSApp.delegate as? AppDelegate)?.showPermissionGuide()
                    }
                    .controlSize(.mini)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    private var appVersionLabel: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "v\(short)"
    }

    // MARK: - Detail

    @ViewBuilder
    private var detailPane: some View {
        switch router.selected {
        case .overview:
            OverviewSettingsPane { target in
                router.selected = target
            }
        case .holdToQuit:
            HoldToQuitSettingsPane()
        case .keepAwake:
            KeepAwakeSettingsPane()
        case .scroll:
            ScrollSettingsPane()
        case .script:
            ScriptSettingsPane {
                router.selected = .spoons
            }
        case .spoons:
            SpoonsSettingsPane()
        }
    }
}

// MARK: - App Catalog (used by AppRuleListView)

/// Small helper that resolves bundle IDs to names/icons for the app lists.
enum AppCatalog {
    struct Entry: Identifiable {
        let bundleID: String
        let label: String
        var id: String { bundleID }
    }

    private static var cache: [String: (String, NSImage?)] = [:]

    static func runningAppEntries() -> [Entry] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .compactMap { app in
                guard let id = app.bundleIdentifier else { return nil }
                return Entry(bundleID: id, label: "\(app.localizedName ?? id)")
            }
            .sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }

    static func displayName(forBundleID bundleID: String) -> String? {
        info(forBundleID: bundleID)?.0
    }

    static func icon(forBundleID bundleID: String) -> NSImage? {
        info(forBundleID: bundleID)?.1
    }

    private static func info(forBundleID bundleID: String) -> (String, NSImage?)? {
        if let cached = cache[bundleID] { return cached }
        guard
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
            let bundle = Bundle(url: url)
        else { return nil }
        let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? bundleID
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 32, height: 32)
        cache[bundleID] = (name, icon)
        return (name, icon)
    }
}
