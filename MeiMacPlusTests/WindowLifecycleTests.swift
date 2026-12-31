import AppKit
import XCTest
@testable import MeiMacPlus

/// Window open/close lifecycle: Esc closes on every open (the window
/// controllers keep their windows after a close), the refresh timers follow
/// the window, and the keep-awake screen change never surfaces a window the
/// user did not have open.
@MainActor
final class WindowLifecycleTests: XCTestCase {

    private var opened: [NSWindow] = []

    override func tearDown() {
        opened.forEach { $0.close() }
        opened = []
        super.tearDown()
    }

    /// An on-screen window that cannot be seen or clicked, so the test host
    /// never gets in the user's way.
    private func ghostWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 40, height: 40),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        return window
    }

    private func escape(in window: NSWindow?,
                        modifiers: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window?.windowNumber ?? 0,
            context: nil,
            characters: "\u{1b}",
            charactersIgnoringModifiers: "\u{1b}",
            isARepeat: false,
            keyCode: 53
        )!
    }

    // MARK: - Esc

    func testEscapeClosesTheWindowOnEveryOpen() {
        let window = ghostWindow()
        opened.append(window)
        WindowEscapeCloser.attach(to: window)

        // First open, then a reopen of the same (cached) window.
        for open in 1...2 {
            window.orderBack(nil)
            XCTAssertTrue(window.isVisible, "open \(open) should be on screen")

            NSApp.sendEvent(escape(in: window))

            XCTAssertFalse(window.isVisible, "Esc should close the window on open \(open)")
        }
    }

    func testSettingsWindowClosesOnEscape() {
        let settings = SettingsWindowController()
        guard let window = settings.window else { return XCTFail("settings window missing") }
        opened.append(window)
        window.ignoresMouseEvents = true
        window.alphaValue = 0

        for open in 1...2 {
            window.orderBack(nil)
            XCTAssertTrue(window.isVisible, "open \(open) should be on screen")

            NSApp.sendEvent(escape(in: window))

            XCTAssertFalse(window.isVisible, "Esc should close settings on open \(open)")
        }
    }

    func testEscapeIgnoresModifiersAndOtherWindows() {
        let watched = ghostWindow()
        let other = ghostWindow()
        opened += [watched, other]
        WindowEscapeCloser.attach(to: watched)
        watched.orderBack(nil)
        other.orderBack(nil)

        NSApp.sendEvent(escape(in: watched, modifiers: .command))
        XCTAssertTrue(watched.isVisible, "⌘Esc is not the close gesture")

        NSApp.sendEvent(escape(in: other))
        XCTAssertTrue(watched.isVisible, "Esc in another window must not close this one")
        XCTAssertTrue(other.isVisible, "the other window is not Esc-enabled")

        NSApp.sendEvent(escape(in: watched))
        XCTAssertFalse(watched.isVisible)
    }

    func testCapsLockEscapeClosesTheWindow() {
        let window = ghostWindow()
        opened.append(window)
        WindowEscapeCloser.attach(to: window)
        window.orderBack(nil)

        // Caps Lock on: the flag plus the device-dependent bits AppKit sets with it.
        let capsLock = NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.capsLock.rawValue | 0x12)
        NSApp.sendEvent(escape(in: window, modifiers: capsLock))

        XCTAssertFalse(window.isVisible, "Caps Lock must not block the Esc close")
    }

    func testEscapeDuringInputMethodCompositionKeepsTheWindow() {
        // A text field being edited through an input method: the field
        // editor carries the composition as marked text.
        let window = ghostWindow()
        opened.append(window)
        WindowEscapeCloser.attach(to: window)
        let editor = NSTextView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        window.contentView?.addSubview(editor)
        window.orderBack(nil)
        window.makeFirstResponder(editor)
        guard let editor = window.firstResponder as? NSTextView else {
            return XCTFail("text view should be first responder")
        }
        editor.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertTrue(editor.hasMarkedText(), "test precondition: a composition is under way")

        NSApp.sendEvent(escape(in: window))
        XCTAssertTrue(window.isVisible, "the first Esc ends the composition, not the window")

        editor.unmarkText()
        NSApp.sendEvent(escape(in: window))
        XCTAssertFalse(window.isVisible, "the next Esc closes the window")
    }

    func testEscapeIsSuppressedWhileHotkeyRecording() {
        let window = ghostWindow()
        opened.append(window)
        WindowEscapeCloser.attach(to: window)
        window.orderBack(nil)

        WindowEscapeCloser.isSuppressed = true
        defer { WindowEscapeCloser.isSuppressed = false }

        NSApp.sendEvent(escape(in: window))
        XCTAssertTrue(window.isVisible, "Esc must not close window while suppressed for hotkey recording")

        WindowEscapeCloser.isSuppressed = false
        NSApp.sendEvent(escape(in: window))
        XCTAssertFalse(window.isVisible, "Esc closes window once suppression ends")
    }

    // MARK: - Refresh timers

    func testConsoleRefreshFollowsTheWindowAcrossAReopen() {
        let console = ScriptConsoleWindowController(store: ScriptLogStore())
        opened.append(console.window!)

        XCTAssertFalse(console.isRefreshing, "nothing to refresh while never shown")

        console.startRefreshing()
        XCTAssertTrue(console.isRefreshing)
        console.windowWillClose(Notification(name: NSWindow.willCloseNotification))
        XCTAssertFalse(console.isRefreshing, "closing the window stops the timer")

        console.startRefreshing()
        XCTAssertTrue(console.isRefreshing, "reopening must refresh again")
        console.stopRefreshing()
        XCTAssertFalse(console.isRefreshing)
    }

    func testMonitorRefreshFollowsTheWindowAcrossAReopen() {
        let monitor = ScrollMonitorWindowController(store: ScrollMonitorStore())
        opened.append(monitor.window!)

        XCTAssertFalse(monitor.isRefreshing, "nothing to refresh while never shown")

        monitor.startRefreshing()
        XCTAssertTrue(monitor.isRefreshing)
        monitor.windowWillClose(Notification(name: NSWindow.willCloseNotification))
        XCTAssertFalse(monitor.isRefreshing, "closing the window stops the timer")

        monitor.startRefreshing()
        XCTAssertTrue(monitor.isRefreshing, "reopening must refresh again")
        monitor.stopRefreshing()
        XCTAssertFalse(monitor.isRefreshing)
    }

    // MARK: - Keep-awake screen change

    func testScreenChangeRestoreOnlyBringsBackWindowsThatWereOnScreen() {
        let neverOpened = ghostWindow()
        let dropped = ghostWindow()
        let stillOpen = ghostWindow()
        opened += [neverOpened, dropped, stillOpen]
        dropped.orderBack(nil)
        stillOpen.orderBack(nil)

        // Snapshot taken when the user toggles "保持清醒".
        let before = DroppedWindowRestore.onScreen([neverOpened, dropped, stillOpen])
        XCTAssertEqual(before, [dropped, stillOpen])

        // What the screen reconfiguration does: one window is ordered out.
        dropped.orderOut(nil)
        DroppedWindowRestore.restore(before)

        XCTAssertTrue(dropped.isVisible, "a window the change dropped comes back")
        XCTAssertTrue(stillOpen.isVisible)
        XCTAssertFalse(neverOpened.isVisible, "a window the user never opened must not surface")
    }

    func testScreenChangeRestoreIgnoresAClosedCachedWindow() {
        // The settings window after "open once, close": its controller — and
        // with it the window object — is still cached by the app.
        let cached = ghostWindow()
        opened.append(cached)
        cached.orderBack(nil)
        cached.close()
        XCTAssertFalse(cached.isVisible)

        let before = DroppedWindowRestore.onScreen([cached])
        DroppedWindowRestore.restore(before)

        XCTAssertFalse(cached.isVisible, "a window the user closed must not surface")
    }

    func testSnapshotRestoreBringsBackDroppedWindowAndFrame() {
        let win = ghostWindow()
        opened.append(win)
        let originalFrame = NSRect(x: 120, y: 120, width: 320, height: 240)
        win.setFrame(originalFrame, display: false)
        win.orderBack(nil)

        let snapshots = DroppedWindowRestore.capture([win])
        XCTAssertEqual(snapshots.count, 1)

        // Simulate display reconfiguration dropping the window and moving it off-screen.
        win.setFrame(NSRect(x: -5000, y: -5000, width: 320, height: 240), display: false)
        win.orderOut(nil)

        DroppedWindowRestore.restoreSnapshots(snapshots, avoidingDisplayID: nil)
        XCTAssertTrue(win.isVisible, "dropped window must become visible again")
        XCTAssertEqual(win.frame, originalFrame, "window relocated off-screen must return to saved frame")
    }

    // MARK: - Automatic Dock policy

    func testDockPolicyFollowsWindowVisibility() {
        let closed = ghostWindow()
        let open = ghostWindow()
        opened += [closed, open]

        XCTAssertEqual(
            DroppedWindowRestore.activationPolicy(for: [closed, open]),
            .accessory,
            "no open windows -> menu bar only"
        )

        open.orderBack(nil)
        XCTAssertEqual(
            DroppedWindowRestore.activationPolicy(for: [closed, open]),
            .regular,
            "open window -> Dock icon visible"
        )
        XCTAssertEqual(
            DroppedWindowRestore.activationPolicy(for: [closed, open], excluding: open),
            .accessory,
            "closing the last open window -> back to menu bar only"
        )
    }

    // MARK: - Popover screen clamping

    func testPopoverFrameClampsWithinScreenBounds() {
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)

        // Overflowing right edge (status item near top-right corner)
        let rightOverflow = NSRect(x: 1300, y: 400, width: 304, height: 460)
        let clampedRight = MenuBarController.clampedPopoverFrame(rightOverflow, within: screen, margin: 8)
        XCTAssertLessThanOrEqual(clampedRight.maxX, screen.maxX - 8)
        XCTAssertGreaterThanOrEqual(clampedRight.minX, screen.minX + 8)

        // Overflowing bottom edge
        let bottomOverflow = NSRect(x: 500, y: -40, width: 304, height: 460)
        let clampedBottom = MenuBarController.clampedPopoverFrame(bottomOverflow, within: screen, margin: 8)
        XCTAssertGreaterThanOrEqual(clampedBottom.minY, screen.minY + 8)
    }
}
