import AppKit
import SwiftUI

/// The menu bar (status item) facade: custom-drawn template icon that
/// reflects the enabled state (and lights up amber during Keep Awake),
/// opening a modern Control Center-style NSPopover.
@MainActor
final class MenuBarController: NSObject {

    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private let popoverModel = MenuBarPopoverModel()
    private var hostingController: NSHostingController<MenuBarPopoverView>?
    private var holdPopoverWorkItem: DispatchWorkItem?
    private weak var owner: AppDelegate?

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
    var onOpenAbout: (() -> Void)?
    var onQuit: (() -> Void)?

    func install(owner: AppDelegate) {
        self.owner = owner
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = Self.statusIcon(enabled: true, keepAwake: false)
            button.toolTip = L("menubar.tooltip")
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        statusItem = item

        wirePopoverActions()
        popover.behavior = .transient
        popover.animates = true
        let hosting = NSHostingController(
            rootView: MenuBarPopoverView(model: popoverModel)
        )
        hosting.sizingOptions = .preferredContentSize
        hostingController = hosting
        popover.contentViewController = hosting
    }

    private func wirePopoverActions() {
        popoverModel.onToggleEnabled = { [weak self] in
            self?.onToggleEnabled?()
        }
        popoverModel.onSetDelay = { [weak self] ms in
            self?.onSetDelay?(ms)
        }
        popoverModel.onToggleKeepAwake = { [weak self] in
            self?.onToggleKeepAwake?()
        }
        popoverModel.onToggleScroll = { [weak self] in
            self?.onToggleScroll?()
        }
        popoverModel.onToggleScript = { [weak self] in
            self?.onToggleScript?()
        }
        popoverModel.onToggleLoginItem = { [weak self] in
            self?.onToggleLoginItem?()
        }
        popoverModel.onOpenSettings = { [weak self] in
            self?.closePopover()
            self?.onOpenSettings?()
        }
        popoverModel.onOpenScrollMonitor = { [weak self] in
            self?.closePopover()
            self?.onOpenScrollMonitor?()
        }
        popoverModel.onOpenScriptConsole = { [weak self] in
            self?.closePopover()
            self?.onOpenScriptConsole?()
        }
        popoverModel.onReloadScripts = { [weak self] in
            self?.onReloadScripts?()
        }
        popoverModel.onOpenScriptHelp = { [weak self] in
            self?.closePopover()
            self?.onOpenScriptHelp?()
        }
        popoverModel.onGrantPermission = { [weak self] in
            self?.closePopover()
            self?.owner?.showPermissionGuide()
        }
        popoverModel.onOpenAbout = { [weak self] in
            self?.closePopover()
            self?.onOpenAbout?()
        }
        popoverModel.onQuit = { [weak self] in
            self?.closePopover()
            self?.onQuit?()
        }
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            closePopover()
        } else if let button = statusItem?.button {
            popoverModel.refresh()
            if let hosting = hostingController {
                let fitting = hosting.view.fittingSize
                if fitting.width > 0 && fitting.height > 0 {
                    popover.contentSize = NSSize(
                        width: max(304, ceil(fitting.width)),
                        height: ceil(fitting.height)
                    )
                }
            }
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            if let popWindow = popover.contentViewController?.view.window {
                popWindow.makeKey()
                if let screen = button.window?.screen ?? NSScreen.main {
                    let clamped = Self.clampedPopoverFrame(
                        popWindow.frame,
                        within: screen.visibleFrame,
                        margin: 8
                    )
                    if clamped != popWindow.frame {
                        popWindow.setFrame(clamped, display: true)
                    }
                }
            }
        }
    }

    /// Ensures the popover window stays completely inside the target screen's
    /// visible frame (e.g. when the status item sits near the right edge).
    static func clampedPopoverFrame(
        _ frame: NSRect,
        within visibleFrame: NSRect,
        margin: CGFloat = 8
    ) -> NSRect {
        var result = frame
        let minX = visibleFrame.minX + margin
        let maxX = visibleFrame.maxX - margin - result.width
        if maxX >= minX {
            result.origin.x = min(max(result.origin.x, minX), maxX)
        } else {
            result.origin.x = visibleFrame.minX
        }
        let minY = visibleFrame.minY + margin
        let maxY = visibleFrame.maxY - margin - result.height
        if maxY >= minY {
            result.origin.y = min(max(result.origin.y, minY), maxY)
        } else {
            result.origin.y = visibleFrame.minY
        }
        return result
    }

    func closePopover() {
        holdPopoverWorkItem?.cancel()
        holdPopoverWorkItem = nil
        popover.behavior = .transient
        if popover.isShown {
            popover.performClose(nil)
        }
    }

    var isPopoverShown: Bool { popover.isShown }

    /// Prevents AppKit from auto-closing the transient popover while a Keep
    /// Awake virtual-display reconfiguration briefly resigns key / changes
    /// screen parameters. Restores `.transient` once the display settles.
    func holdPopoverAcrossDisplayChange(duration: TimeInterval = 1.8) {
        guard popover.isShown else { return }
        holdPopoverWorkItem?.cancel()
        popover.behavior = .applicationDefined
        let item = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.popover.behavior = .transient
                self.holdPopoverWorkItem = nil
            }
        }
        holdPopoverWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: item)
    }

    /// Re-clamps the popover onto the status button's current screen if a
    /// display reconfiguration shifted it while open.
    func keepPopoverOnScreenIfShown() {
        guard popover.isShown,
              let popWindow = popover.contentViewController?.view.window,
              let screen = statusItem?.button?.window?.screen ?? NSScreen.main
        else { return }
        let clamped = Self.clampedPopoverFrame(
            popWindow.frame,
            within: screen.visibleFrame,
            margin: 8
        )
        if clamped != popWindow.frame {
            popWindow.setFrame(clamped, display: true)
        }
        if !popWindow.isVisible {
            popWindow.orderFrontRegardless()
        }
    }

    /// Visibility of the menu bar icon itself (hs.menuIcon).
    var isIconVisible: Bool {
        get { statusItem?.isVisible ?? true }
        set { statusItem?.isVisible = newValue }
    }

    func setIconVisible(_ visible: Bool) {
        statusItem?.isVisible = visible
    }

    func refresh() {
        guard let settings = owner?.settings else { return }
        statusItem?.button?.image = Self.statusIcon(
            enabled: settings.enabled,
            keepAwake: settings.keepAwakeOnLidClose
        )
        statusItem?.button?.toolTip = settings.keepAwakeOnLidClose
            ? L("menubar.tooltip.awake")
            : L("menubar.tooltip")
        popoverModel.refresh()
    }

    // MARK: - Status icon

    /// Crisp Retina vector menu bar icon echoing the app icon: a 270° open
    /// progress arc with a "+" tucked into the top-right gap and a bold
    /// centered "M". Template monochrome in normal mode (dimmed when paused),
    /// and warm amber when Keep Awake is active.
    static func statusIcon(enabled: Bool, keepAwake: Bool) -> NSImage {
        let dimension: CGFloat = 18
        let alpha: CGFloat = (enabled || keepAwake) ? 1.0 : 0.36
        let tintColor: NSColor = keepAwake
            ? NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.08, alpha: 1.0)
            : NSColor.black.withAlphaComponent(alpha)

        let image = NSImage(size: NSSize(width: dimension, height: dimension), flipped: false) { _ in
            let center = NSPoint(x: dimension / 2, y: dimension / 2)
            let radius: CGFloat = 7.1

            // 1. 270° open progress arc (leaves top-right 12→3 o'clock open for the "+")
            let arc = NSBezierPath()
            arc.appendArc(
                withCenter: center,
                radius: radius,
                startAngle: 5,
                endAngle: 95,
                clockwise: true
            )
            arc.lineWidth = 1.8
            arc.lineCapStyle = .round
            tintColor.setStroke()
            arc.stroke()

            // 2. Crisp vector "+" tucked into the top-right open notch
            let plusCenter = NSPoint(x: center.x + 5.1, y: center.y + 5.1)
            let arm: CGFloat = 2.15
            let plus = NSBezierPath()
            plus.move(to: NSPoint(x: plusCenter.x - arm, y: plusCenter.y))
            plus.line(to: NSPoint(x: plusCenter.x + arm, y: plusCenter.y))
            plus.move(to: NSPoint(x: plusCenter.x, y: plusCenter.y - arm))
            plus.line(to: NSPoint(x: plusCenter.x, y: plusCenter.y + arm))
            plus.lineWidth = 1.55
            plus.lineCapStyle = .round
            plus.stroke()

            // 3. Crisp geometric "M" centered inside the ring
            let mW: CGFloat = 6.2
            let mH: CGFloat = 5.8
            let left = center.x - mW / 2 - 0.15
            let right = center.x + mW / 2 - 0.15
            let bottom = center.y - mH / 2 - 0.2
            let top = center.y + mH / 2 - 0.2
            let midX = (left + right) / 2
            let midY = bottom + mH * 0.36

            let mPath = NSBezierPath()
            mPath.move(to: NSPoint(x: left, y: bottom))
            mPath.line(to: NSPoint(x: left, y: top))
            mPath.line(to: NSPoint(x: midX, y: midY))
            mPath.line(to: NSPoint(x: right, y: top))
            mPath.line(to: NSPoint(x: right, y: bottom))
            mPath.lineWidth = 1.65
            mPath.lineCapStyle = .round
            mPath.lineJoinStyle = .round
            mPath.stroke()

            return true
        }

        image.isTemplate = !keepAwake
        return image
    }
}
