import AppKit
import SwiftUI

/// View model bridging live permission/login state and MenuBarController actions
/// into the Control Center popover.
@MainActor
final class MenuBarPopoverModel: ObservableObject {
    @Published var trusted: Bool = CmdQInterceptor.isProcessTrusted()
    @Published var launchAtLogin: Bool = LoginItemManager.isEnabled

    var onToggleEnabled: (() -> Void)?
    var onSetDelay: ((Int) -> Void)?
    var onOpenSettings: (() -> Void)?
    var onToggleLoginItem: (() -> Void)?
    var onToggleKeepAwake: (() -> Void)?
    var onToggleScroll: (() -> Void)?
    var onOpenScrollMonitor: (() -> Void)?
    var onToggleScript: (() -> Void)?
    var onOpenScriptConsole: (() -> Void)?
    var onReloadScripts: (() -> Void)?
    var onOpenScriptHelp: (() -> Void)?
    var onGrantPermission: (() -> Void)?
    var onOpenAbout: (() -> Void)?
    var onQuit: (() -> Void)?

    func refresh() {
        trusted = CmdQInterceptor.isProcessTrusted()
        launchAtLogin = LoginItemManager.isEnabled
    }
}

/// 304px macOS Control Center-style menu bar popover:
/// header + 2×2 interactive module tiles + segmented ⌘Q delay + quick tools + footer.
struct MenuBarPopoverView: View {
    @ObservedObject var model: MenuBarPopoverModel
    @ObservedObject private var settings = AppSettings.shared

    private let delayPresets = [500, 1000, 2000, 3000]

    var body: some View {
        VStack(spacing: 12) {
            header

            if !model.trusted {
                permissionBanner
            }

            // 2x2 Interactive Module Tiles
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                moduleTile(
                    title: L("menubar.quitProtection"),
                    subtitle: L("menubar.tile.hold.sub", Double(settings.delayMilliseconds) / 1000),
                    status: (settings.enabled && model.trusted) ? L("menubar.tile.on") : L("menubar.tile.off"),
                    icon: "command",
                    tint: .blue,
                    isOn: settings.enabled && model.trusted,
                    isDisabled: !model.trusted
                ) {
                    model.onToggleEnabled?()
                }

                moduleTile(
                    title: L("menubar.keepAwake"),
                    subtitle: L("menubar.tile.awake.sub"),
                    status: settings.keepAwakeOnLidClose ? L("menubar.tile.awake.on") : L("menubar.tile.off"),
                    icon: "sun.max.fill",
                    tint: .orange,
                    isOn: settings.keepAwakeOnLidClose,
                    isDisabled: false
                ) {
                    model.onToggleKeepAwake?()
                }

                moduleTile(
                    title: L("menubar.scroll"),
                    subtitle: L("menubar.tile.scroll.sub"),
                    status: (settings.scrollEnabled && model.trusted) ? L("menubar.tile.on") : L("menubar.tile.off"),
                    icon: "computermouse.fill",
                    tint: .teal,
                    isOn: settings.scrollEnabled && model.trusted,
                    isDisabled: !model.trusted
                ) {
                    model.onToggleScroll?()
                }

                moduleTile(
                    title: L("menubar.scripting"),
                    subtitle: L("menubar.tile.script.sub"),
                    status: settings.scriptEnabled
                        ? L("menubar.tile.script.spoons", settings.spoonsEnabled.count)
                        : L("menubar.tile.off"),
                    icon: "terminal.fill",
                    tint: .purple,
                    isOn: settings.scriptEnabled,
                    isDisabled: false
                ) {
                    model.onToggleScript?()
                }
            }

            // Segmented ⌘Q Hold Delay Strip
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L("menubar.delay"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(L("menubar.delay.seconds", Double(settings.delayMilliseconds) / 1000))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .monospacedDigit()
                }

                HStack(spacing: 4) {
                    ForEach(delayPresets, id: \.self) { ms in
                        let selected = settings.delayMilliseconds == ms
                        Button {
                            model.onSetDelay?(ms)
                        } label: {
                            Text(String(format: "%.1fs", Double(ms) / 1000))
                                .font(.system(size: 11, weight: selected ? .semibold : .regular, design: .monospaced))
                                .foregroundStyle(selected ? Color.white : Color.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(selected ? Color.accentColor : Color.primary.opacity(0.06))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )

            // Quick Tools Card
            VStack(spacing: 0) {
                toolRow(
                    title: L("menubar.scriptConsole"),
                    icon: "terminal",
                    isEnabled: settings.scriptEnabled
                ) {
                    model.onOpenScriptConsole?()
                }
                Divider().opacity(0.5).padding(.horizontal, 10)
                toolRow(
                    title: L("menubar.reloadScripts"),
                    icon: "arrow.clockwise",
                    isEnabled: settings.scriptEnabled
                ) {
                    model.onReloadScripts?()
                }
                Divider().opacity(0.5).padding(.horizontal, 10)
                toolRow(
                    title: L("menubar.scrollMonitor"),
                    icon: "waveform.path.ecg",
                    isEnabled: settings.scrollEnabled
                ) {
                    model.onOpenScrollMonitor?()
                }
                Divider().opacity(0.5).padding(.horizontal, 10)
                toolRow(
                    title: L("menubar.scriptHelp"),
                    icon: "book",
                    isEnabled: true
                ) {
                    model.onOpenScriptHelp?()
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )

            // Footer
            HStack(spacing: 10) {
                Button {
                    model.onToggleLoginItem?()
                    model.refresh()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: model.launchAtLogin ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 11))
                            .foregroundStyle(model.launchAtLogin ? Color.accentColor : Color.secondary)
                        Text(L("menubar.launchAtLogin"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Button(L("menubar.popover.settings")) {
                    model.onOpenSettings?()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

                Button(L("menubar.popover.quit")) {
                    model.onQuit?()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.red.opacity(0.85))
            }
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 304)
        .onAppear {
            model.refresh()
        }
    }

    // MARK: - Subviews

    private var header: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                Text("M+")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 1) {
                Text("MeiMacPlus")
                    .font(.system(size: 13, weight: .semibold))
                HStack(spacing: 4) {
                    Circle()
                        .fill(model.trusted ? Color.green : Color.orange)
                        .frame(width: 6, height: 6)
                    Text(model.trusted ? L("menubar.status.ready") : L("menubar.status.noPermission"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                model.onOpenSettings?()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )
            }
            .buttonStyle(.plain)
            .help(L("menubar.settings"))
        }
    }

    private var permissionBanner: some View {
        Button {
            model.onGrantPermission?()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(.orange)
                Text(L("menubar.grantPermission"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.orange.opacity(0.14))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.orange.opacity(0.30), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func moduleTile(
        title: String,
        subtitle: String,
        status: String,
        icon: String,
        tint: Color,
        isOn: Bool,
        isDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    CapabilityIconBadge(systemName: icon, tint: isOn ? tint : .secondary, size: 28, filled: isOn)
                    Spacer()
                    Text(status)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isOn ? tint : .secondary)
                        .lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isOn ? tint.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isOn ? tint.opacity(0.32) : Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1.0)
    }

    private func toolRow(
        title: String,
        icon: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(isEnabled ? Color.secondary : Color.secondary.opacity(0.4))
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(isEnabled ? Color.primary : Color.secondary.opacity(0.6))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}
