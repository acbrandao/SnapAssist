import AppKit
import SnapAssistCore
import SwiftUI

/// Shows the Snap Layouts picker for the focused window, then (optionally) hands over to
/// Snap Assist so the user can fill the remaining regions with other windows.
final class LayoutSelectorController {
    static let shared = LayoutSelectorController()
    private init() {}

    private var panel: KeyablePanel?
    private var target: WindowElement?
    private var targetDisplay: Display?

    var isVisible: Bool { panel?.isVisible ?? false }

    func toggle() { isVisible ? close() : show() }

    func show() {
        close()
        SnapAssistFillController.shared.end()
        guard let window = WindowDetector.shared.focusedWindow() else {
            Toast.show("No window to snap", symbol: "macwindow.badge.plus")
            return
        }
        guard SnapEngine.shared.isEligible(window) else { return }
        let layouts = SnapLayoutManager.shared.enabledLayouts
        guard !layouts.isEmpty else {
            Toast.show("All layouts are disabled in Settings", symbol: "square.grid.2x2")
            return
        }
        let frame = window.frame
        let display = frame.flatMap { SnapEngine.shared.targetDisplay(forWindowFrame: $0) } ?? DisplayManager.shared.mainDisplay
        target = window
        targetDisplay = display

        let activeIndex = layouts.firstIndex { $0.id == SnapLayoutManager.shared.activeLayoutID } ?? 0
        let model = LayoutSelectorModel(layouts: layouts, selectedIndex: activeIndex,
                                        appName: window.title.isEmpty ? window.appName : "\(window.appName) — \(window.title)",
                                        appIcon: window.app?.icon)
        model.onPick = { [weak self] layout, region in self?.pick(layout, region) }
        model.onCancel = { [weak self] in self?.close() }

        let panel = KeyablePanel(contentRect: .zero)
        let size = panel.setTranslucentContent(LayoutSelectorView(model: model))
        panel.keyHandler = { model.handle($0) }
        panel.onResignKey = { [weak self] in self?.close() }
        panel.setFrameOrigin(origin(for: size, windowFrame: frame, display: display))
        self.panel = panel
        panel.fadeIn()
    }

    func close() {
        guard let panel else { return }
        self.panel = nil
        panel.fadeOut()
    }

    private func pick(_ layout: SnapLayout, _ region: Int) {
        guard let window = target, let display = targetDisplay else { close(); return }
        close()
        SnapLayoutManager.shared.activeLayoutID = layout.id
        let result = SnapEngine.shared.snap(window, to: layout.regions[region], on: display)
        SnapEngine.shared.report(result, for: window)
        guard result.isSuccess else { return }
        if AppSettings.shared.snapAssistFill && layout.regions.count > 1 {
            // Give the snap (and any animation) a moment before showing the fill picker.
            let delay = AppSettings.shared.animationDuration + 0.08
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                SnapAssistFillController.shared.start(layout: layout, filledRegion: region, window: window, display: display)
            }
        }
    }

    /// Placement in Cocoa coordinates according to the user's preference.
    private func origin(for size: NSSize, windowFrame: CGRect?, display: Display?) -> NSPoint {
        let dm = DisplayManager.shared
        let screen = display?.cocoaFrame ?? NSScreen.main?.frame ?? .zero
        let visible = display.map { dm.toCocoa($0.visibleFrame) } ?? screen
        var origin: NSPoint
        switch AppSettings.shared.selectorPlacement {
        case .nearWindow:
            if let wf = windowFrame {
                let c = dm.toCocoa(wf)
                // Just below the window's title bar, horizontally centred on the window.
                origin = NSPoint(x: c.midX - size.width / 2, y: c.maxY - 44 - size.height)
            } else {
                origin = NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
            }
        case .screenCenter:
            origin = NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
        case .nearCursor:
            let m = NSEvent.mouseLocation
            origin = NSPoint(x: m.x - size.width / 2, y: m.y - size.height - 12)
        case .topOfScreen:
            origin = NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 12)
        }
        let clamped = SnapGeometry.clamp(CGRect(origin: origin, size: size), into: visible.insetBy(dx: 8, dy: 8))
        return clamped.origin
    }
}
