import AppKit
import CoreGraphics

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
            .map { CGDirectDisplayID($0.uint32Value) }
    }
}

/// Recovering app windows after a screen reconfiguration — creating or
/// destroying the keep-awake virtual display can make AppKit order our
/// windows out or relocate them onto the headless virtual display.
/// Windows that were on screen are brought back to a physical display,
/// and only those: a window the user never opened, or already closed,
/// must stay hidden however long its controller has been cached.
@MainActor
enum DroppedWindowRestore {

    struct Snapshot {
        let window: NSWindow
        let frame: NSRect
        let wasKey: Bool
    }

    /// Snapshot to take right before the displays change.
    static func onScreen(_ windows: [NSWindow]) -> [NSWindow] {
        windows.filter(\.isVisible)
    }

    /// Rich snapshot including window frame and key state, used to recover
    /// both dropped windows and windows relocated onto a headless virtual display.
    static func capture(_ windows: [NSWindow]) -> [Snapshot] {
        windows
            .filter(\.isVisible)
            .map { Snapshot(window: $0, frame: $0.frame, wasKey: $0.isKeyWindow) }
    }

    /// Call right after the change with the snapshot: brings back the
    /// windows it lost. A window that is still on screen is left alone —
    /// it keeps its place in the z-order. orderFrontRegardless works even
    /// while the app is not the active one.
    static func restore(_ snapshot: [NSWindow]) {
        for window in snapshot where !window.isVisible {
            window.orderFrontRegardless()
        }
    }

    /// Restores both visibility and physical-screen placement for snapshots
    /// captured before a virtual display transition.
    static func restoreSnapshots(
        _ snapshots: [Snapshot],
        avoidingDisplayID: CGDirectDisplayID?,
        screens: [NSScreen] = NSScreen.screens
    ) {
        let physicalScreens = screens.filter { screen in
            guard let avoid = avoidingDisplayID else { return true }
            return screen.displayID != avoid
        }
        let fallbackScreen = physicalScreens.first ?? screens.first

        for item in snapshots {
            let window = item.window
            let onVirtualDisplay = avoidingDisplayID != nil
                && window.screen?.displayID == avoidingDisplayID
            let offAllPhysicalScreens = !physicalScreens.isEmpty
                && !physicalScreens.contains(where: { $0.visibleFrame.intersects(window.frame) })

            if onVirtualDisplay || offAllPhysicalScreens, let targetScreen = fallbackScreen {
                let targetFrame: NSRect
                if physicalScreens.contains(where: { $0.visibleFrame.intersects(item.frame) }) {
                    targetFrame = item.frame
                } else {
                    targetFrame = centeredFrame(size: item.frame.size, in: targetScreen.visibleFrame)
                }
                window.setFrame(targetFrame, display: true)
            }

            if !window.isVisible {
                if item.wasKey {
                    window.makeKeyAndOrderFront(nil)
                } else {
                    window.orderFrontRegardless()
                }
            } else if onVirtualDisplay || offAllPhysicalScreens {
                window.orderFrontRegardless()
            }
        }
    }

    /// Pure geometry helper: centers a window size within a visible screen frame,
    /// clamping its origin inside the frame if the window is larger than the screen.
    static func centeredFrame(size: NSSize, in visibleFrame: NSRect) -> NSRect {
        let x = visibleFrame.minX + max(0, (visibleFrame.width - size.width) / 2)
        let y = visibleFrame.minY + max(0, (visibleFrame.height - size.height) / 2)
        return NSRect(origin: NSPoint(x: x, y: y), size: size)
    }

    /// Pure Dock activation policy helper: `.regular` whenever at least one
    /// managed window is open (visible or miniaturized), `.accessory` otherwise.
    static func activationPolicy(
        for windows: [NSWindow],
        excluding excluded: NSWindow? = nil
    ) -> NSApplication.ActivationPolicy {
        let hasOpen = windows.contains { window in
            if let excluded, window === excluded { return false }
            return window.isVisible || window.isMiniaturized
        }
        return hasOpen ? .regular : .accessory
    }
}
