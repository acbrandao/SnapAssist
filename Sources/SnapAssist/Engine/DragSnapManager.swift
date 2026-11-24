import AppKit
import SnapAssistCore
import SwiftUI

/// Drag-to-snap. macOS offers no API to intercept another app's window drag, so this uses a
/// passive global mouse monitor (requires Accessibility permission, observes only — never
/// blocks or alters events): when a left-button drag actually moves a window (its origin
/// changes while its size does not) and the cursor reaches a screen edge, a translucent
/// preview is shown; on release the window is snapped to the previewed region.
final class DragSnapManager {
    static let shared = DragSnapManager()
    private init() {}

    private struct DragState {
        var downPoint: CGPoint
        var events = 0
        var resolved = false
        var window: WindowElement?
        var initialFrame: CGRect = .zero
        var moving = false
        var zone: DragZone?
        var display: Display?
        var previewShown = false
    }

    private var monitors: [Any] = []
    private var state: DragState?
    private var pendingPreview: DispatchWorkItem?
    private let preview = SnapPreviewWindow()
    private let settings = AppSettings.shared

    var isRunning: Bool { !monitors.isEmpty }

    func setEnabled(_ enabled: Bool) {
        if enabled == isRunning { return }
        if enabled {
            let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
            if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] e in self?.handle(e) }) {
                monitors.append(m)
            }
        } else {
            monitors.forEach(NSEvent.removeMonitor)
            monitors.removeAll()
            cancel()
        }
    }

    /// Re-installs the monitor (after wake or a permission change).
    func reset() {
        let was = isRunning
        setEnabled(false)
        if was { setEnabled(true) }
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            cancel()
            state = DragState(downPoint: DisplayManager.shared.cursorLocation)
        case .leftMouseDragged:
            dragged()
        case .leftMouseUp:
            released()
        default:
            break
        }
    }

    private func dragged() {
        guard var s = state else { return }
        s.events += 1
        defer { state = s }

        if !s.resolved {
            // Hit-test lazily on the first drag event so plain clicks cost nothing.
            s.resolved = true
            if let w = WindowDetector.shared.window(at: s.downPoint), w.isStandardWindow,
               SnapEngine.shared.isEligible(w, silent: true), let f = w.frame {
                s.window = w
                s.initialFrame = f
            }
        }
        guard let window = s.window else { return }

        if !s.moving {
            // Sample the window frame on a few early events to tell a move from a resize or
            // a drag inside the window's content (text selection, scrolling, etc.).
            guard s.events % 2 == 0 else { return }
            guard s.events < 60, let f = window.frame else { s.window = nil; return }
            let sameSize = abs(f.width - s.initialFrame.width) < 1 && abs(f.height - s.initialFrame.height) < 1
            let moved = abs(f.minX - s.initialFrame.minX) > 2 || abs(f.minY - s.initialFrame.minY) > 2
            if !sameSize { s.window = nil; return }
            if !moved { return }
            s.moving = true
        }

        let point = DisplayManager.shared.cursorLocation
        guard let display = DisplayManager.shared.display(at: point) else { return }
        let detector = DragZoneDetector(edgeThreshold: settings.edgeThreshold, cornerSize: settings.cornerSize)
        let zone = detector.zone(for: point, in: display.frame, blockedEdges: DisplayManager.shared.sharedEdges(of: display))
        guard zone != s.zone || display != s.display else { return }

        s.zone = zone
        s.display = display
        pendingPreview?.cancel()
        guard let zone else {
            s.previewShown = false
            preview.hide()
            return
        }
        let target = SnapEngine.shared.frame(for: zone.unitRect, on: display)
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.state?.zone == zone else { return }
            self.state?.previewShown = true
            self.preview.show(axFrame: target)
        }
        pendingPreview = work
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.activationDelayMs / 1000, execute: work)
    }

    private func released() {
        defer { cancel() }
        guard let s = state, s.moving, s.previewShown, let zone = s.zone, let display = s.display, let window = s.window else { return }
        // Let the app finish processing its own drag before resizing the window.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [settings] in
            let result = SnapEngine.shared.snap(window, to: zone.unitRect, on: display)
            SnapEngine.shared.report(result, for: window)
            if result.isSuccess, settings.snapSoundEnabled { settings.snapSound.play() }
        }
    }

    private func cancel() {
        pendingPreview?.cancel()
        pendingPreview = nil
        state = nil
        preview.hide()
    }
}

/// The translucent rectangle showing where a dragged window will land.
final class SnapPreviewWindow {
    private var window: NSWindow?

    func show(axFrame: CGRect) {
        let frame = DisplayManager.shared.toCocoa(axFrame).insetBy(dx: 4, dy: 4)
        let w = window ?? makeWindow()
        window = w
        if w.isVisible {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.12
                w.animator().setFrame(frame, display: true)
            }
        } else {
            // Grow out of the target's centre for a subtle entrance.
            let start = NSRect(x: frame.midX - frame.width * 0.4, y: frame.midY - frame.height * 0.4,
                               width: frame.width * 0.8, height: frame.height * 0.8)
            w.setFrame(start, display: false)
            w.alphaValue = 0
            w.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                w.animator().setFrame(frame, display: true)
                w.animator().alphaValue = 1
            }
        }
    }

    func hide() {
        guard let w = window, w.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.1
            w.animator().alphaValue = 0
        }, completionHandler: { w.orderOut(nil) })
    }

    private func makeWindow() -> NSWindow {
        let w = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.ignoresMouseEvents = true
        w.level = .floating
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]
        w.contentView = NSHostingView(rootView: SnapPreviewView())
        return w
    }
}

private struct SnapPreviewView: View {
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        let accent = settings.accent.color
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        ZStack {
            switch settings.previewStyle {
            case .frosted:
                shape.fill(.ultraThinMaterial)
                shape.fill(accent.opacity(0.18))
            case .filled:
                shape.fill(accent.opacity(0.32))
            case .outline:
                shape.fill(accent.opacity(0.06))
            }
            shape.strokeBorder(accent.opacity(0.9), lineWidth: settings.previewStyle == .outline ? 3 : 2)
        }
    }
}
