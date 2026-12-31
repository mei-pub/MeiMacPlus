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
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(model: popoverModel)
        )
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
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func closePopover() {
        if popover.isShown {
            popover.performClose(nil)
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

    /// Monochrome template icon: a thin ring (echoing the app icon) and a
    /// centered "M+". Reduced opacity when both features are off. While
    /// keep-awake is on, a non-template copy is filled orange (the same
    /// treatment Awayke uses) so the icon reads as "lit".
    static func statusIcon(enabled: Bool, keepAwake: Bool) -> NSImage {
        let dimension = CGFloat(17)
        let image = NSImage(size: NSSize(width: dimension, height: dimension))
        image.lockFocus()

        let ink = NSColor.black.withAlphaComponent((enabled || keepAwake) ? 1.0 : 0.32)

        let rect = NSRect(x: 1.25, y: 1.25, width: dimension - 2.5, height: dimension - 2.5)
        let path = NSBezierPath(ovalIn: rect)
        path.lineWidth = 1.6
        path.lineCapStyle = .round

        ink.setStroke()
        path.stroke()

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 7.5, weight: .semibold),
            .foregroundColor: ink,
        ]
        let glyph = NSAttributedString(string: "M+", attributes: attributes)
        let size = glyph.size()
        glyph.draw(at: NSPoint(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2
        ))

        image.unlockFocus()
        image.isTemplate = true

        guard keepAwake else { return image }
        // "Lit" variant: fill the drawn pixels with orange, preserving alpha.
        let lit = image.copy() as! NSImage
        lit.isTemplate = false
        lit.lockFocus()
        NSColor(red: 1.0, green: 0.6, blue: 0.1, alpha: 1.0).set()
        NSRect(origin: .zero, size: lit.size).fill(using: .sourceAtop)
        lit.unlockFocus()
        return lit
    }
}
