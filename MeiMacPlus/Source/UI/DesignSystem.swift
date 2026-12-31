import AppKit
import SwiftUI

/// Shared visual metrics and reusable macOS 13+ SwiftUI primitives for MeiMacPlus.
enum UIMetrics {
    static let windowDefaultSize = NSSize(width: 840, height: 580)
    static let windowMinSize = NSSize(width: 760, height: 500)
    static let sidebarWidth: CGFloat = 216
    static let detailMaxWidth: CGFloat = 580
    static let cardCornerRadius: CGFloat = 11
    static let rowHorizontalPadding: CGFloat = 14
    static let rowVerticalPadding: CGFloat = 10
}

/// Grouped surface card matching modern macOS System Settings.
struct SurfaceCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: UIMetrics.cardCornerRadius, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: UIMetrics.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

/// Subtle inset divider aligned with card row padding.
struct CardDivider: View {
    var body: some View {
        Divider()
            .opacity(0.6)
            .padding(.horizontal, UIMetrics.rowHorizontalPadding)
    }
}

/// Standard horizontal setting row with optional subtitle and trailing control.
struct SettingRow<Control: View>: View {
    let title: String
    var subtitle: String?
    var showsTopDivider: Bool = false
    private let control: Control

    init(
        _ title: String,
        subtitle: String? = nil,
        showsTopDivider: Bool = false,
        @ViewBuilder control: () -> Control
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showsTopDivider = showsTopDivider
        self.control = control()
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsTopDivider {
                CardDivider()
            }
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                control
            }
            .padding(.horizontal, UIMetrics.rowHorizontalPadding)
            .padding(.vertical, UIMetrics.rowVerticalPadding)
        }
    }
}

/// Page header at the top of each settings pane.
struct PaneHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    private let trailing: Trailing

    init(
        _ title: String,
        subtitle: String,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            trailing
        }
    }
}

/// Small uppercase-style section label above a card.
struct SectionLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}

/// Tinted rounded-square icon badge used in sidebar, overview cards, and popover tiles.
struct CapabilityIconBadge: View {
    let systemName: String
    let tint: Color
    var size: CGFloat = 28
    var filled: Bool = false

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(filled ? Color.white : tint)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(filled ? tint : tint.opacity(0.15))
            )
    }
}

/// Compact pill status indicator.
struct StatusPill: View {
    let text: String
    let color: Color
    var showDot: Bool = true

    var body: some View {
        HStack(spacing: 5) {
            if showDot {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
            }
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(0.14))
        )
    }
}

/// Reusable app bundle-ID rule list (used by Hold-to-Quit whitelist/blacklist and Scroll blacklist).
struct AppRuleListView: View {
    @Binding var items: [String]
    let headerDescription: String?
    let emptyText: String
    let addRunningLabel: String
    let pickLabel: String
    let manualPlaceholder: String
    let addLabel: String

    @State private var runningSelection: String?
    @State private var manualBundleID = ""
    @State private var showManualInput = false

    var body: some View {
        SurfaceCard {
            if let headerDescription, !headerDescription.isEmpty {
                Text(headerDescription)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, UIMetrics.rowHorizontalPadding)
                    .padding(.vertical, 9)
                    .background(Color.primary.opacity(0.03))
                Divider().opacity(0.6)
            }

            if items.isEmpty {
                Text(emptyText)
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .center)
                    .padding(.horizontal, UIMetrics.rowHorizontalPadding)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element) { idx, bundleID in
                        if idx > 0 {
                            CardDivider()
                        }
                        HStack(spacing: 10) {
                            if let icon = AppCatalog.icon(forBundleID: bundleID) {
                                Image(nsImage: icon)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 22, height: 22)
                            } else {
                                Image(systemName: "app.dashed")
                                    .font(.system(size: 16))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 22, height: 22)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(AppCatalog.displayName(forBundleID: bundleID) ?? bundleID)
                                    .font(.system(size: 13, weight: .medium))
                                Text(verbatim: bundleID)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                items.removeAll { $0 == bundleID }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.red.opacity(0.8))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, UIMetrics.rowHorizontalPadding)
                        .padding(.vertical, 8)
                    }
                }
            }

            Divider().opacity(0.6)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Picker(addRunningLabel, selection: $runningSelection) {
                        Text(pickLabel).tag(String?.none)
                        ForEach(AppCatalog.runningAppEntries()) { entry in
                            Text(entry.label).tag(String?.some(entry.bundleID))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 220)
                    .onChange(of: runningSelection) { selected in
                        if let id = selected {
                            addBundleID(id)
                            runningSelection = nil
                        }
                    }

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showManualInput.toggle()
                        }
                    } label: {
                        Text(manualPlaceholder.components(separatedBy: "，").first ?? "Bundle ID")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if showManualInput {
                    HStack(spacing: 8) {
                        TextField(manualPlaceholder, text: $manualBundleID)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))
                            .onSubmit(addManual)
                        Button(addLabel, action: addManual)
                            .controlSize(.small)
                            .disabled(manualBundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .padding(.horizontal, UIMetrics.rowHorizontalPadding)
            .padding(.vertical, 10)
        }
    }

    private func addManual() {
        let id = manualBundleID.trimmingCharacters(in: .whitespaces)
        guard !id.isEmpty else { return }
        addBundleID(id)
        manualBundleID = ""
    }

    private func addBundleID(_ id: String) {
        if !items.contains(id) {
            items.append(id)
            items.sort()
        }
    }
}
