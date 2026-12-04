import AppKit

/// Recovering app windows after a screen reconfiguration — creating or
/// destroying the keep-awake virtual display can make AppKit order our
/// windows out. Windows that were on screen are brought back, and only
/// those: a window the user never opened, or already closed, must stay
/// hidden however long its controller has been cached.
@MainActor
enum DroppedWindowRestore {

    /// Snapshot to take right before the displays change.
    static func onScreen(_ windows: [NSWindow]) -> [NSWindow] {
        windows.filter(\.isVisible)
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
}
