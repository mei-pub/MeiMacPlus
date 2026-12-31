import AppKit

/// Closes a window when the user presses Esc in it.
///
/// The monitor is installed once and lives as long as the process. The
/// window is referenced weakly: it stays covered every time it is reopened
/// (the window controllers keep their windows after a close) and is never
/// kept alive by the monitor.
enum WindowEscapeCloser {

    /// Temporarily suppresses Esc-to-close while a modal inline control
    /// (such as the hotkey recorder capsule) is capturing keystrokes.
    static var isSuppressed = false

    static func attach(to window: NSWindow) {
        weak var target = window
        _ = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let target, shouldClose(event, in: target) else { return event }
            target.close()
            return nil
        }
    }

    /// Whether `event` is the close gesture for `window`: Esc on its own,
    /// aimed at that window, with no input-method composition under way in
    /// it. The monitor sees keys before the input method does, so a
    /// composing text field keeps its first Esc — that one ends the
    /// composition, as it does in other apps.
    static func shouldClose(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard !isSuppressed,
              isPlainEscape(event),
              (event.window ?? NSApp.keyWindow) === window
        else { return false }
        if let editor = window.firstResponder as? NSTextView, editor.hasMarkedText() {
            return false
        }
        return true
    }

    /// Esc on its own. Caps Lock state and the device-dependent flag bits
    /// are ignored.
    private static func isPlainEscape(_ event: NSEvent) -> Bool {
        event.keyCode == 53 &&
            event.modifierFlags
                .intersection(.deviceIndependentFlagsMask)
                .subtracting(.capsLock)
                .isEmpty
    }
}
