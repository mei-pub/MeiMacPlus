import SwiftUI

/// Usage text for one spoon, read from the assembler's spoon_usage.json.
struct SpoonUsage: Codable, Equatable {
    var how: String?
    var triggers: [String]?
    var mappingKey: String?
    var requires: [String]?
    var trigger: String?
    var text: String?
    var zh: String?
    var en: String?
}

enum SpoonUsageStore {
    private static var cache: [String: SpoonUsage]?
    private static let lock = NSLock()

    static func usage(for name: String) -> SpoonUsage? {
        lock.lock(); defer { lock.unlock() }
        if let cache { return cache[name] }
        guard let url = Bundle.main.resourceURL?
            .appendingPathComponent("spoon_usage.json"),
            let data = try? Data(contentsOf: url),
            let dict = try? JSONDecoder().decode([String: SpoonUsage].self, from: data)
        else { cache = [:]; return nil }
        cache = dict
        return cache?[name]
    }
}

enum SpoonFilterMode: String, CaseIterable, Identifiable {
    case all
    case enabled
    case hotkey

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return L("settings.spoons.filter.all")
        case .enabled: return L("settings.spoons.filter.enabled")
        case .hotkey: return L("settings.spoons.filter.hotkey")
        }
    }
}

/// Dedicated Spoons manager: searchable, filterable card-row list with
/// native click-to-record hotkey capsules instead of a cramped 4-column table.
struct SpoonsManagerCard: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var filter = ""
    @State private var filterMode: SpoonFilterMode = .all

    private var visible: [SpoonSummary] {
        SpoonCatalog.all.filter { spoon in
            switch filterMode {
            case .all:
                break
            case .enabled:
                if !settings.spoonsEnabled.contains(spoon.name) { return false }
            case .hotkey:
                let triggers = usage(for: spoon.name)?.triggers ?? []
                if !triggers.contains("hotkey") { return false }
            }
            if filter.isEmpty { return true }
            let u = usage(for: spoon.name)
            return spoon.name.localizedCaseInsensitiveContains(filter)
                || spoon.zh.localizedCaseInsensitiveContains(filter)
                || spoon.en.localizedCaseInsensitiveContains(filter)
                || (u?.text?.localizedCaseInsensitiveContains(filter) ?? false)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PaneHeader(
                L("settings.section.spoons"),
                subtitle: L("settings.spoons.subtitle")
            ) {
                StatusPill(
                    text: L("settings.spoons.count", settings.spoonsEnabled.count, SpoonCatalog.all.count),
                    color: settings.spoonsEnabled.isEmpty ? .secondary : .accentColor,
                    showDot: !settings.spoonsEnabled.isEmpty
                )
            }

            if !settings.scriptEnabled {
                HStack(spacing: 10) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(.orange)
                    Text(L("settings.spoons.disabledBanner"))
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(L("settings.spoons.enableScript")) {
                        settings.scriptEnabled = true
                    }
                    .controlSize(.small)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.orange.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.25), lineWidth: 1)
                )
            }

            // Search + Filter pills
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField(L("settings.spoons.filter"), text: $filter)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !filter.isEmpty {
                        Button {
                            filter = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )

                HStack(spacing: 4) {
                    ForEach(SpoonFilterMode.allCases) { mode in
                        Button {
                            filterMode = mode
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(filterMode == mode ? Color.white : Color.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(filterMode == mode ? Color.accentColor : Color.primary.opacity(0.05))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Scrollable Card List
            SurfaceCard {
                if visible.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 20))
                            .foregroundStyle(.tertiary)
                        Text(L("settings.spoons.empty"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 140)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(visible.enumerated()), id: \.element.id) { idx, spoon in
                                if idx > 0 {
                                    CardDivider()
                                }
                                spoonRow(spoon)
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func spoonRow(_ spoon: SpoonSummary) -> some View {
        let isEnabled = settings.spoonsEnabled.contains(spoon.name)
        let u = usage(for: spoon.name)
        let descriptionText = (u?.text?.isEmpty == false ? u?.text : nil) ?? spoon.zh

        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(spoon.name)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if isEnabled {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                    }

                    if let triggerNote = u?.trigger, !triggerNote.isEmpty {
                        Text(triggerNote)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.orange)
                            .lineLimit(1)
                    }
                }

                Text(descriptionText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            HStack(spacing: 12) {
                triggerControl(for: spoon)

                Toggle("", isOn: enableBinding(for: spoon.name))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, UIMetrics.rowHorizontalPadding)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func triggerControl(for spoon: SpoonSummary) -> some View {
        let declared = usage(for: spoon.name)?.triggers ?? ["external"]
        if declared.contains("hotkey") {
            HotkeyRecorderView(
                mods: modsBinding(for: spoon.name),
                key: keyBinding(for: spoon.name)
            )
        } else if declared.contains("interval") {
            HStack(spacing: 4) {
                TextField("", value: minutesBinding(for: spoon.name), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
                    .frame(width: 44)
                Text(L("settings.spoons.trigger.minutes"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        } else if declared.contains("external") {
            Text(L("settings.spoons.how.config"))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
        } else {
            Text(L("settings.spoons.how.auto"))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
        }
    }

    private func usage(for name: String) -> SpoonUsage? {
        SpoonUsageStore.usage(for: name)
    }

    private func modsBinding(for name: String) -> Binding<[String]> {
        Binding(
            get: { settings.spoonsTriggers[name]?.mods ?? [] },
            set: { newMods in
                var cfg = settings.spoonsTriggers[name] ?? SpoonTrigger()
                cfg.type = "hotkey"
                cfg.mods = newMods
                settings.spoonsTriggers[name] = cfg
            }
        )
    }

    private func keyBinding(for name: String) -> Binding<String> {
        Binding(
            get: { settings.spoonsTriggers[name]?.key ?? "" },
            set: { newKey in
                var cfg = settings.spoonsTriggers[name] ?? SpoonTrigger()
                cfg.type = "hotkey"
                cfg.key = newKey
                settings.spoonsTriggers[name] = cfg
            }
        )
    }

    private func minutesBinding(for name: String) -> Binding<Int> {
        Binding(
            get: { max(1, settings.spoonsTriggers[name]?.minutes ?? 5) },
            set: { m in
                var cfg = settings.spoonsTriggers[name] ?? SpoonTrigger()
                cfg.type = "interval"
                cfg.minutes = max(1, m)
                settings.spoonsTriggers[name] = cfg
            }
        )
    }

    private func enableBinding(for name: String) -> Binding<Bool> {
        Binding(
            get: { settings.spoonsEnabled.contains(name) },
            set: { on in
                if on {
                    settings.spoonsEnabled.insert(name)
                } else {
                    settings.spoonsEnabled.remove(name)
                }
            }
        )
    }
}
