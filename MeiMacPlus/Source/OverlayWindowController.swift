import AppKit
import SwiftUI

/// View-model state of the on-screen hold indicator.
final class OverlayModel: ObservableObject {
    @Published var fraction: Double = 0
    @Published var completed = false
    @Published var appName: String = ""
    @Published var appIcon: NSImage?
    @Published var remaining: TimeInterval = 0
}

/// The centered glass card shown while the user holds ⌘Q:
/// a progress ring around "Q", the target app, and the remaining time.
struct OverlayView: View {
    @ObservedObject var model: OverlayModel

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.10), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: model.completed ? 1 : max(0.004, model.fraction))
                    .stroke(
                        model.completed
                            ? AnyShapeStyle(Color.green)
                            : AnyShapeStyle(
                                AngularGradient(
                                    colors: [
                                        Color(nsColor: NSColor.systemBlue.withAlphaComponent(0.75)),
                                        Color(nsColor: NSColor.controlAccentColor)
                                    ],
                                    center: .center
                                )
                            ),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1 / 60), value: model.fraction)

                if model.completed {
                    Image(systemName: "checkmark")
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.green)
                } else {
                    Text(verbatim: "Q")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .overlay(alignment: .topTrailing) {
                            Text(verbatim: "⌘")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .offset(x: 13, y: 2)
                        }
                }
            }
            .frame(width: 108, height: 108)

            if !model.appName.isEmpty {
                HStack(spacing: 7) {
                    if let icon = model.appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 18, height: 18)
                    }
                    Text(model.appName)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
                .frame(maxWidth: 184)
            }

            if model.completed {
                Text(L("overlay.quitting"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.green)
            } else {
                Text(L("overlay.hint", model.remaining))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(EdgeInsets(top: 24, leading: 26, bottom: 20, trailing: 26))
        .frame(width: 220, height: 242)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }
}

/// Owns the borderless, non-activating panel that presents `OverlayView`.
final class OverlayWindowController {

    private var panel: NSPanel?
    private let model = OverlayModel()
    /// Bumped by every show/hide; pending removal work is discarded when a
    /// newer show supersedes it, so a fast re-show can never be ordered out
    /// by a stale hide.
    private var generation = 0

    var isVisible: Bool { panel?.isVisible ?? false }

    func show(app: NSRunningApplication?, delay: TimeInterval) {
        generation += 1
        let view = OverlayView(model: model)
        let hosting = NSHostingView(rootView: view)

        let p: NSPanel
        if let existing = panel {
            p = existing
            p.contentView = hosting
        } else {
            p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 220, height: 242),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            p.ignoresMouseEvents = true
            p.hidesOnDeactivate = false
            p.contentView = hosting
            panel = p
        }

        model.fraction = 0
        model.completed = false
        model.remaining = delay
        model.appName = app?.localizedName ?? L("overlay.unknownApp")
        model.appIcon = app?.icon

        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let size = p.frame.size
            p.setFrame(
                NSRect(
                    x: visible.midX - size.width / 2,
                    y: visible.midY - size.height / 2,
                    width: size.width,
                    height: size.height
                ),
                display: false
            )
        }

        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.08
            p.animator().alphaValue = 1
        }
    }

    func update(fraction: Double, remaining: TimeInterval) {
        guard panel?.isVisible == true, !model.completed else { return }
        model.fraction = fraction
        model.remaining = remaining
    }

    /// Flash the completion state, then fade out.
    func showCompletion(thenHideAfter delay: TimeInterval = 0.35) {
        guard panel?.isVisible == true else { return }
        model.completed = true
        model.fraction = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            MainActor.assumeIsolated {
                self?.hide()
            }
        }
    }

    func hide() {
        guard let p = panel else { return }
        generation += 1
        let myGeneration = generation

        guard p.isVisible else {
            p.alphaValue = 0
            p.orderOut(nil)
            return
        }

        let fade = 0.12
        NSAnimationContext.runAnimationGroup { context in
            context.duration = fade
            p.animator().alphaValue = 0
        }
        // Deterministic removal: never depend on the animation completion
        // handler (window animator animations do not reliably report
        // completion), and never remove a newer session's panel.
        DispatchQueue.main.asyncAfter(deadline: .now() + fade + 0.05) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == myGeneration else { return }
                if p.alphaValue < 0.05 {
                    p.orderOut(nil)
                }
            }
        }
    }
}
