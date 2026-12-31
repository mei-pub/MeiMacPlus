import AppKit
import SwiftUI

/// Pure conversion & formatting helper between macOS NSEvent keystrokes and
/// Hammerspoon `hs.hotkey.bind(mods, key, ...)` vocabulary.
enum HotkeyFormatter {

    private static let canonicalOrder = ["cmd", "alt", "ctrl", "shift"]

    private static let symbolMap: [String: String] = [
        "cmd": "⌘",
        "alt": "⌥",
        "ctrl": "⌃",
        "shift": "⇧",
    ]

    private static let specialKeyCodes: [UInt16: String] = [
        36: "return",
        48: "tab",
        49: "space",
        76: "return",
        122: "f1",
        120: "f2",
        99: "f3",
        118: "f4",
        96: "f5",
        97: "f6",
        98: "f7",
        100: "f8",
        101: "f9",
        109: "f10",
        103: "f11",
        111: "f12",
        123: "left",
        124: "right",
        125: "down",
        126: "up",
    ]

    private static let displayKeyNames: [String: String] = [
        "space": "Space",
        "return": "↩",
        "tab": "⇥",
        "left": "←",
        "right": "→",
        "up": "↑",
        "down": "↓",
    ]

    static func canonicalMods(from flags: NSEvent.ModifierFlags) -> [String] {
        let clean = flags.intersection(.deviceIndependentFlagsMask)
        var result: [String] = []
        if clean.contains(.command) { result.append("cmd") }
        if clean.contains(.option) { result.append("alt") }
        if clean.contains(.control) { result.append("ctrl") }
        if clean.contains(.shift) { result.append("shift") }
        return result
    }

    static func keyName(from keyCode: UInt16, charactersIgnoringModifiers: String?) -> String? {
        if let special = specialKeyCodes[keyCode] {
            return special
        }
        guard let chars = charactersIgnoringModifiers?.trimmingCharacters(in: .whitespacesAndNewlines),
              !chars.isEmpty
        else { return nil }
        let lower = chars.lowercased()
        guard lower.count == 1, let scalar = lower.unicodeScalars.first, scalar.isASCII, scalar.value >= 33 else {
            return nil
        }
        return lower
    }

    static func isFunctionKey(_ key: String) -> Bool {
        guard key.hasPrefix("f"), let n = Int(key.dropFirst()), (1...20).contains(n) else {
            return false
        }
        return true
    }

    static func isValidCombo(mods: [String], key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return false }
        return !mods.isEmpty || isFunctionKey(trimmed)
    }

    static func displayString(mods: [String], key: String) -> String {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return "" }
        let orderedMods = canonicalOrder.filter { mods.contains($0) }
        var parts = orderedMods.compactMap { symbolMap[$0] }
        if let pretty = displayKeyNames[trimmed] {
            parts.append(pretty)
        } else {
            parts.append(trimmed.uppercased())
        }
        return parts.joined(separator: " ")
    }
}

/// Native macOS click-to-record shortcut capsule for Spoon hotkeys.
/// - Click to enter recording mode (suppresses `WindowEscapeCloser`).
/// - Press a valid key combination to save.
/// - Press Esc to cancel; press Delete/Backspace to clear.
struct HotkeyRecorderView: View {
    @Binding var mods: [String]
    @Binding var key: String

    @State private var isRecording = false
    @State private var monitor: Any?

    private var formatted: String {
        HotkeyFormatter.displayString(mods: mods, key: key)
    }

    var body: some View {
        HStack(spacing: 4) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(labelText)
                    .font(.system(size: 11, weight: .medium, design: formatted.isEmpty && !isRecording ? .default : .monospaced))
                    .foregroundStyle(isRecording ? Color.accentColor : (formatted.isEmpty ? Color.secondary : Color.primary))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isRecording ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(isRecording ? Color.accentColor : Color.primary.opacity(0.14), lineWidth: isRecording ? 1.5 : 1)
                    )
            }
            .buttonStyle(.plain)

            if !formatted.isEmpty && !isRecording {
                Button {
                    mods = []
                    key = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .help(L("hotkey.clear"))
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private var labelText: String {
        if isRecording {
            return L("hotkey.recording")
        }
        return formatted.isEmpty ? L("hotkey.record") : formatted
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        WindowEscapeCloser.isSuppressed = true

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Esc cancels recording
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            // Delete / Forward Delete clears the binding
            if event.keyCode == 51 || event.keyCode == 117 {
                mods = []
                key = ""
                stopRecording()
                return nil
            }
            let capturedMods = HotkeyFormatter.canonicalMods(from: event.modifierFlags)
            if let capturedKey = HotkeyFormatter.keyName(
                from: event.keyCode,
                charactersIgnoringModifiers: event.charactersIgnoringModifiers
            ), HotkeyFormatter.isValidCombo(mods: capturedMods, key: capturedKey) {
                mods = capturedMods
                key = capturedKey
                stopRecording()
                return nil
            }
            NSSound.beep()
            return nil
        }
    }

    private func stopRecording() {
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
        if isRecording {
            isRecording = false
            WindowEscapeCloser.isSuppressed = false
        }
    }
}
