import AppKit
import SwiftUI

/// Navigation sections in the redesigned sidebar Settings window.
enum SettingsSection: String, CaseIterable, Identifiable {
    case overview
    case holdToQuit
    case keepAwake
    case scroll
    case script
    case spoons

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return L("settings.section.overview")
        case .holdToQuit: return L("settings.section.hold")
        case .keepAwake: return L("settings.section.keepAwake")
        case .scroll: return L("settings.section.scroll")
        case .script: return L("settings.section.script")
        case .spoons: return L("settings.section.spoons")
        }
    }

    var icon: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .holdToQuit: return "command"
        case .keepAwake: return "sun.max"
        case .scroll: return "computermouse"
        case .script: return "terminal"
        case .spoons: return "sparkles"
        }
    }

    var tint: Color {
        switch self {
        case .overview: return .accentColor
        case .holdToQuit: return .blue
        case .keepAwake: return .orange
        case .scroll: return .teal
        case .script: return .purple
        case .spoons: return .orange
        }
    }
}

/// Shared scrollable detail container that constrains content to a comfortable reading width.
struct DetailPaneCanvas<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                content
            }
            .frame(maxWidth: UIMetrics.detailMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 26)
            .padding(.vertical, 22)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - 1. Overview

struct OverviewSettingsPane: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var launchAtLogin = LoginItemManager.isEnabled
    let onNavigate: (SettingsSection) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        DetailPaneCanvas {
            PaneHeader(
                L("settings.section.overview"),
                subtitle: L("settings.overview.subtitle")
            )

            LazyVGrid(columns: columns, spacing: 12) {
                capabilityCard(
                    title: L("settings.section.hold"),
                    summary: L("settings.overview.hold.summary", Double(settings.delayMilliseconds) / 1000),
                    action: L("settings.overview.hold.action"),
                    icon: "command",
                    tint: .blue,
                    isOn: $settings.enabled,
                    destination: .holdToQuit
                )

                capabilityCard(
                    title: L("settings.section.keepAwake"),
                    summary: L("settings.overview.awake.summary"),
                    action: L("settings.overview.awake.action"),
                    icon: "sun.max.fill",
                    tint: .orange,
                    isOn: $settings.keepAwakeOnLidClose,
                    destination: .keepAwake
                )

                capabilityCard(
                    title: L("settings.section.scroll"),
                    summary: L("settings.overview.scroll.summary", settings.scrollDurationMS, settings.scrollGain),
                    action: L("settings.overview.scroll.action"),
                    icon: "computermouse.fill",
                    tint: .teal,
                    isOn: $settings.scrollEnabled,
                    destination: .scroll
                )

                capabilityCard(
                    title: L("settings.section.script"),
                    summary: L("settings.overview.script.summary", settings.spoonsEnabled.count),
                    action: L("settings.overview.script.action"),
                    icon: "terminal.fill",
                    tint: .purple,
                    isOn: $settings.scriptEnabled,
                    destination: .spoons
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(L("settings.overview.behavior"))
                SurfaceCard {
                    SettingRow(
                        L("settings.behavior.launchAtLogin.title"),
                        subtitle: L("settings.behavior.launchAtLogin.sub")
                    ) {
                        Toggle("", isOn: $launchAtLogin)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .onChange(of: launchAtLogin) { on in
                                if !LoginItemManager.setEnabled(on) {
                                    launchAtLogin = LoginItemManager.isEnabled
                                }
                            }
                    }

                    SettingRow(
                        L("settings.behavior.menuIcon"),
                        subtitle: L("settings.behavior.menuIcon.sub"),
                        showsTopDivider: true
                    ) {
                        Toggle("", isOn: $settings.menuBarIconVisible)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .disabled(!settings.dockIconVisible)
                            .help(settings.dockIconVisible ? "" : L("settings.behavior.menuIcon.disabled"))
                    }

                    SettingRow(
                        L("settings.behavior.dock"),
                        subtitle: L("settings.behavior.dock.sub"),
                        showsTopDivider: true
                    ) {
                        Toggle("", isOn: $settings.dockIconVisible)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                }
            }
        }
    }

    private func capabilityCard(
        title: String,
        summary: String,
        action: String,
        icon: String,
        tint: Color,
        isOn: Binding<Bool>,
        destination: SettingsSection
    ) -> some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    CapabilityIconBadge(systemName: icon, tint: tint, size: 32, filled: isOn.wrappedValue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text(summary)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Toggle("", isOn: isOn)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }

                Button {
                    onNavigate(destination)
                } label: {
                    HStack(spacing: 4) {
                        Text(action)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
        }
    }
}

// MARK: - 2. Hold to Quit

struct HoldToQuitSettingsPane: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        DetailPaneCanvas {
            PaneHeader(
                L("settings.section.hold"),
                subtitle: L("settings.hold.subtitle")
            ) {
                Toggle("", isOn: $settings.enabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            SurfaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L("settings.hold.duration"))
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text(L("settings.delay.value", Double(settings.delayMilliseconds) / 1000))
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                            .monospacedDigit()
                    }
                    Slider(
                        value: Binding(
                            get: { Double(settings.delayMilliseconds) },
                            set: { settings.delayMilliseconds = Int($0) }
                        ),
                        in: Double(AppSettings.minDelayMs)...Double(AppSettings.maxDelayMs),
                        step: 100
                    )
                    HStack {
                        Text("0.2s")
                        Spacer()
                        Text("1.0s")
                        Spacer()
                        Text("3.0s")
                        Spacer()
                        Text("5.0s")
                    }
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, UIMetrics.rowHorizontalPadding)
                .padding(.vertical, 12)

                SettingRow(
                    L("settings.overlay"),
                    subtitle: L("settings.hold.overlay.sub"),
                    showsTopDivider: true
                ) {
                    Toggle("", isOn: $settings.displayOverlay)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionLabel(L("settings.section.whitelist"))
                    Spacer()
                    Picker("", selection: $settings.invertList) {
                        Text(L("settings.whitelist.mode.exclude")).tag(false)
                        Text(L("settings.whitelist.mode.onlyProtect")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 210)
                }

                AppRuleListView(
                    items: $settings.whitelist,
                    headerDescription: settings.invertList
                        ? L("settings.whitelist.footer.inverted")
                        : L("settings.whitelist.footer.normal"),
                    emptyText: L("settings.whitelist.empty"),
                    addRunningLabel: L("settings.whitelist.addRunning"),
                    pickLabel: L("settings.whitelist.pick"),
                    manualPlaceholder: L("settings.whitelist.manualPlaceholder"),
                    addLabel: L("settings.whitelist.add")
                )
            }
        }
    }
}

// MARK: - 3. Keep Awake

struct KeepAwakeSettingsPane: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        DetailPaneCanvas {
            PaneHeader(
                L("settings.section.keepAwake"),
                subtitle: L("settings.awake.subtitle")
            ) {
                Toggle("", isOn: $settings.keepAwakeOnLidClose)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            // Live Hero Status Card
            SurfaceCard {
                HStack(spacing: 14) {
                    CapabilityIconBadge(
                        systemName: settings.keepAwakeOnLidClose ? "sun.max.fill" : "moon.fill",
                        tint: settings.keepAwakeOnLidClose ? .orange : .secondary,
                        size: 46,
                        filled: settings.keepAwakeOnLidClose
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text(settings.keepAwakeOnLidClose
                            ? L("settings.awake.hero.on.title")
                            : L("settings.awake.hero.off.title"))
                            .font(.system(size: 14, weight: .semibold))
                        Text(settings.keepAwakeOnLidClose
                            ? L("settings.awake.hero.on.sub")
                            : L("settings.awake.hero.off.sub"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                }
                .padding(16)
            }

            // Two structured explanation cards
            HStack(alignment: .top, spacing: 12) {
                SurfaceCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(L("settings.awake.card.mechanism.title"), systemImage: "display")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L("settings.awake.card.mechanism.body"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                }

                SurfaceCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(L("settings.awake.card.notes.title"), systemImage: "exclamationmark.triangle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.orange)
                        Text(L("settings.awake.card.notes.body"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                }
            }
        }
    }
}

// MARK: - 4. Mouse Scroll

struct ScrollSettingsPane: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        DetailPaneCanvas {
            PaneHeader(
                L("settings.section.scroll"),
                subtitle: L("settings.scroll.subtitle")
            ) {
                Toggle("", isOn: $settings.scrollEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            SurfaceCard {
                SettingRow(
                    L("settings.scroll.smooth"),
                    subtitle: L("settings.scroll.smooth.sub")
                ) {
                    Toggle("", isOn: $settings.scrollSmoothEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }

                if settings.scrollSmoothEnabled {
                    CardDivider()
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(L("settings.scroll.preset"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            HStack(spacing: 6) {
                                presetPill(L("settings.scroll.preset.snappy"), duration: 200, gain: 1.0)
                                presetPill(L("settings.scroll.preset.balanced"), duration: 300, gain: 1.0)
                                presetPill(L("settings.scroll.preset.silky"), duration: 500, gain: 1.4)
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(L("settings.scroll.duration"))
                                    .font(.system(size: 12))
                                Spacer()
                                Text(L("settings.scroll.duration.value", settings.scrollDurationMS))
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(Color.accentColor)
                                    .monospacedDigit()
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(settings.scrollDurationMS) },
                                    set: { settings.scrollDurationMS = Int($0) }
                                ),
                                in: Double(AppSettings.minScrollDurationMS)...Double(AppSettings.maxScrollDurationMS),
                                step: 50
                            )
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(L("settings.scroll.gain"))
                                    .font(.system(size: 12))
                                Spacer()
                                Text(L("settings.scroll.gain.value", settings.scrollGain))
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(Color.accentColor)
                                    .monospacedDigit()
                            }
                            Slider(
                                value: $settings.scrollGain,
                                in: AppSettings.minScrollGain...AppSettings.maxScrollGain,
                                step: 0.1
                            )
                        }
                    }
                    .padding(.horizontal, UIMetrics.rowHorizontalPadding)
                    .padding(.vertical, 12)
                }

                SettingRow(L("settings.scroll.reverseVertical"), showsTopDivider: true) {
                    Toggle("", isOn: $settings.scrollReverseVertical)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }

                SettingRow(L("settings.scroll.reverseHorizontal"), showsTopDivider: true) {
                    Toggle("", isOn: $settings.scrollReverseHorizontal)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }
            .disabled(!settings.scrollEnabled)
            .opacity(settings.scrollEnabled ? 1.0 : 0.55)

            SurfaceCard {
                SettingRow(
                    L("scrollmonitor.title"),
                    subtitle: L("settings.scroll.monitor.sub")
                ) {
                    Button(L("settings.scroll.openMonitor")) {
                        (NSApp.delegate as? AppDelegate)?.showScrollMonitor()
                    }
                    .controlSize(.small)
                    .disabled(!settings.scrollEnabled)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(L("settings.scroll.section.blacklist"))
                AppRuleListView(
                    items: $settings.scrollBlacklist,
                    headerDescription: nil,
                    emptyText: L("settings.scroll.blacklist.empty"),
                    addRunningLabel: L("settings.scroll.blacklist.addRunning"),
                    pickLabel: L("settings.scroll.blacklist.pick"),
                    manualPlaceholder: L("settings.scroll.blacklist.manualPlaceholder"),
                    addLabel: L("settings.scroll.blacklist.add")
                )
                .disabled(!settings.scrollEnabled)
                .opacity(settings.scrollEnabled ? 1.0 : 0.55)
            }
        }
    }

    private func presetPill(_ title: String, duration: Int, gain: Double) -> some View {
        let isSelected = settings.scrollDurationMS == duration && abs(settings.scrollGain - gain) < 0.05
        return Button {
            settings.scrollDurationMS = duration
            settings.scrollGain = gain
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isSelected ? Color.white : Color.secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 5. Lua Scripting

struct ScriptSettingsPane: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var isChoosingFolder = false
    let onOpenSpoons: () -> Void

    private var activeDirectory: String {
        ScriptConfig.prepareConfigDir(customPath: settings.scriptCustomPath).path
    }

    var body: some View {
        DetailPaneCanvas {
            PaneHeader(
                L("settings.section.script"),
                subtitle: L("settings.script.subtitle")
            ) {
                Toggle("", isOn: $settings.scriptEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            SurfaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L("settings.script.dir.title"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        StatusPill(
                            text: LuaRuntime.shared.isRunning
                                ? L("scriptconsole.status.running")
                                : L("scriptconsole.status.stopped"),
                            color: LuaRuntime.shared.isRunning ? .green : .secondary
                        )
                    }

                    HStack(spacing: 8) {
                        Text(activeDirectory)
                            .font(.system(size: 11, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                            .foregroundStyle(.primary)
                        Spacer()
                        Button(L("settings.script.reveal")) {
                            ScriptConfig.ensureDirectory()
                            NSWorkspace.shared.activateFileViewerSelecting([ScriptConfig.configDir])
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11, weight: .medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(0.04))
                    )

                    HStack(spacing: 8) {
                        Button(L("settings.script.reload")) {
                            (NSApp.delegate as? AppDelegate)?.reloadScripts()
                        }
                        .disabled(!settings.scriptEnabled)

                        Button(L("settings.script.console")) {
                            (NSApp.delegate as? AppDelegate)?.showScriptConsole()
                        }
                        .disabled(!settings.scriptEnabled)

                        Button(L("settings.script.help")) {
                            (NSApp.delegate as? AppDelegate)?.showScriptHelp()
                        }

                        Spacer()

                        if !settings.scriptCustomPath.isEmpty {
                            Button(L("settings.script.useDefault")) {
                                settings.scriptCustomPath = ""
                            }
                            .controlSize(.small)
                        }
                        Button(L("settings.script.choose")) {
                            isChoosingFolder = true
                        }
                        .controlSize(.small)
                    }
                }
                .padding(.horizontal, UIMetrics.rowHorizontalPadding)
                .padding(.vertical, 12)

                SettingRow(
                    L("settings.behavior.consoleOnTop"),
                    subtitle: L("settings.script.consoleOnTop.sub"),
                    showsTopDivider: true
                ) {
                    Toggle("", isOn: $settings.consoleOnTop)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }
            .fileImporter(
                isPresented: $isChoosingFolder,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                if let url = try? result.get().first {
                    settings.scriptCustomPath = url.path
                }
            }

            // Bridge card to dedicated Spoons section
            SurfaceCard {
                HStack(spacing: 12) {
                    CapabilityIconBadge(systemName: "sparkles", tint: .orange, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("settings.script.spoonsBridge.title"))
                            .font(.system(size: 13, weight: .semibold))
                        Text(L("settings.script.spoonsBridge.sub"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(L("settings.script.spoonsBridge.action")) {
                        onOpenSpoons()
                    }
                    .controlSize(.small)
                }
                .padding(14)
            }

            Text(L("settings.script.files.footer"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }
}

// MARK: - 6. Spoons

struct SpoonsSettingsPane: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpoonsManagerCard()
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
