import AppKit
import SnapAssistCore

/// Turns snap actions into concrete frames and applies them.
final class SnapEngine {
    static let shared = SnapEngine()

    private let settings = AppSettings.shared
    private let windows = WindowManager.shared
    private let displays = DisplayManager.shared
    private let detector = WindowDetector.shared

    /// Invoked when an action needs Accessibility permission that hasn't been granted.
    var onPermissionMissing: (() -> Void)?
    /// Invoked for `.showLayoutSelector`.
    var onShowLayoutSelector: (() -> Void)?

    private init() {}

    // MARK: Entry point for shortcuts and menu commands

    func perform(_ action: SnapAction) {
        switch action {
        case .toggleEnabled:
            settings.isEnabled.toggle()
            Toast.show(settings.isEnabled ? "SnapAssist On" : "SnapAssist Off",
                       symbol: settings.isEnabled ? "square.grid.2x2.fill" : "square.grid.2x2")
            return
        case .showLayoutSelector:
            guard settings.isEnabled else { return }
            guard AccessibilityManager.shared.isTrusted else { onPermissionMissing?(); return }
            onShowLayoutSelector?()
            return
        case .tileWindows:
            guard settings.isEnabled else { return }
            guard AccessibilityManager.shared.isTrusted else { onPermissionMissing?(); return }
            tileWindows()
            return
        default:
            break
        }
        guard settings.isEnabled else { return }
        guard AccessibilityManager.shared.isTrusted else { onPermissionMissing?(); return }
        guard let window = detector.focusedWindow() else {
            Toast.show("No window to snap", symbol: "macwindow.badge.plus")
            return
        }
        guard isEligible(window) else { return }
        report(execute(action, on: window), for: window)
    }

    /// Checks app exclusions and full-screen state, explaining any refusal to the user.
    func isEligible(_ window: WindowElement, silent: Bool = false) -> Bool {
        if let id = window.bundleID, settings.excludedBundleIDs.contains(id) {
            if !silent { Toast.show("\(window.appName) is excluded from snapping", symbol: "nosign") }
            return false
        }
        if window.isFullScreen {
            if !silent { Toast.show("Exit full screen to snap this window", symbol: "arrow.down.right.and.arrow.up.left") }
            return false
        }
        return true
    }

    func report(_ result: SnapResult, for window: WindowElement) {
        if case let .failed(message) = result, settings.showFeedbackHUD {
            Toast.show("Can't snap \(window.appName): \(message)", symbol: "exclamationmark.triangle")
        }
    }

    // MARK: Frame computation

    func workArea(of display: Display) -> CGRect {
        display.workArea(respectDockAndMenuBar: settings.respectDockAndMenuBar)
    }

    func frame(for unit: UnitRect, on display: Display) -> CGRect {
        let spacing = settings.spacing(for: display)
        return SnapGeometry.frame(for: unit, in: workArea(of: display), margins: spacing.margins, gap: spacing.gap)
    }

    func targetDisplay(forWindowFrame frame: CGRect) -> Display? {
        if settings.targetDisplay == .cursorDisplay, let d = displays.displayUnderCursor() { return d }
        return displays.display(for: frame) ?? displays.mainDisplay
    }

    // MARK: Execution

    /// Executes a window action synchronously (unless animation is on) and returns the outcome.
    @discardableResult
    func execute(_ action: SnapAction, on window: WindowElement, animated: Bool = true) -> SnapResult {
        guard let current = window.frame else { return .failed(AXHelpers.describe(.cannotComplete)) }
        guard let display = targetDisplay(forWindowFrame: current) else { return .failed("no display found") }
        let duration = animated ? settings.animationDuration : 0

        switch action {
        case .restore:
            guard let original = windows.originalFrame(for: window) else {
                return .failed("no previous size is saved for this window")
            }
            let destination = displays.display(for: original) ?? display
            let result = windows.setFrame(original, of: window, area: workArea(of: destination), remember: false, duration: duration)
            windows.forget(window)
            return result

        case .center:
            let goal = SnapGeometry.centered(size: current.size, in: workArea(of: display))
            return windows.setFrame(goal, of: window, area: workArea(of: display), duration: duration)

        case .nextDisplay, .previousDisplay:
            let next = displays.cycle(from: display, step: action == .nextDisplay ? 1 : -1)
            guard next.id != display.id else { return .failed("only one display is connected") }
            return move(window, frame: current, from: display, to: next, duration: duration)

        case .showLayoutSelector, .toggleEnabled, .tileWindows:
            return .failed("not a window action")

        default:
            guard var unit = action.unitRect else { return .failed("unsupported action") }
            var destination = display
            // Windows-style: pressing ←/→ again on a window already snapped to that half moves
            // it to the adjacent display's opposite half.
            if settings.moveAcrossDisplays, action == .leftHalf || action == .rightHalf,
               SnapGeometry.approximatelyEqual(current, frame(for: unit, on: display), tolerance: 6),
               let neighbor = displays.neighbor(of: display, horizontalStep: action == .leftHalf ? -1 : 1) {
                destination = neighbor
                unit = (action == .leftHalf ? SnapAction.rightHalf : SnapAction.leftHalf).unitRect!
            }
            return windows.setFrame(frame(for: unit, on: destination), of: window, area: workArea(of: destination), duration: duration)
        }
    }

    // MARK: Tile Windows

    /// Windows "Tile Windows" would arrange on `display`, frontmost first (the focused window
    /// always leads, so it gets the first/largest region).
    func tileCandidates(on display: Display, focused: WindowElement?) -> [WindowElement] {
        var windows = detector.visibleWindows().filter { w in
            guard isEligible(w, silent: true), w.isMovable, let f = w.frame else { return false }
            return displays.display(for: f)?.id == display.id
        }
        if let focused, let idx = windows.firstIndex(of: focused), idx != 0 {
            windows.remove(at: idx)
            windows.insert(focused, at: 0)
        }
        return Array(windows.prefix(TileLayout.maxWindows))
    }

    /// Arranges every visible window on the active display: 2 → 50/50, 3 → columns or
    /// main + two, 4 → quadrants, 5+ → an even grid. Each window can still be restored
    /// individually with "Restore Previous Size".
    @discardableResult
    func tileWindows(on requested: Display? = nil, animated: Bool = true, showFeedback: Bool = true) -> [(WindowElement, SnapResult)] {
        let focused = detector.focusedWindow()
        let display = requested
            ?? focused?.frame.flatMap { targetDisplay(forWindowFrame: $0) }
            ?? displays.displayUnderCursor()
            ?? displays.mainDisplay
        guard let display else { return [] }

        let windows = tileCandidates(on: display, focused: focused)
        guard !windows.isEmpty else {
            if showFeedback { Toast.show("No windows to tile on this display", symbol: "rectangle.split.2x2") }
            return []
        }
        let regions = TileLayout.regions(count: windows.count, threeWindowStyle: settings.tileThreeStyle)
        var results: [(WindowElement, SnapResult)] = []
        for (window, region) in zip(windows, regions) {
            results.append((window, snap(window, to: region, on: display, animated: animated)))
        }
        // Keep the original stacking order: raise back-to-front so the focused window stays on top.
        for window in windows.reversed() { window.raise() }
        focused?.focus()

        if showFeedback {
            let failed = results.filter { !$0.1.isSuccess }.map { $0.0.appName }
            if failed.isEmpty {
                Toast.show("Tiled \(windows.count) window\(windows.count == 1 ? "" : "s")", symbol: "rectangle.split.2x2")
            } else {
                Toast.show("Tiled \(windows.count - failed.count) of \(windows.count) — couldn't move \(failed.joined(separator: ", "))",
                           symbol: "exclamationmark.triangle")
            }
        }
        return results
    }

    /// Snaps a window into a unit region of a display (used by layouts, groups and drag-to-snap).
    @discardableResult
    func snap(_ window: WindowElement, to unit: UnitRect, on display: Display, animated: Bool = true) -> SnapResult {
        windows.setFrame(frame(for: unit, on: display), of: window, area: workArea(of: display),
                         duration: animated ? settings.animationDuration : 0)
    }

    /// Moves a window to another display keeping its relative position and size.
    private func move(_ window: WindowElement, frame current: CGRect, from: Display, to: Display, duration: Double) -> SnapResult {
        let fromArea = workArea(of: from), toArea = workArea(of: to)
        let goal: CGRect
        if let snapped = windows.lastSnappedFrame(for: window), SnapGeometry.approximatelyEqual(snapped, current, tolerance: 6) {
            // A snapped window keeps its region (e.g. left half stays left half).
            let unit = SnapGeometry.unitRect(of: current, in: fromArea)
            goal = frame(for: unit, on: to)
        } else {
            // A free-floating window keeps its size where possible and its relative position.
            let size = CGSize(width: min(current.width, toArea.width), height: min(current.height, toArea.height))
            let rx = fromArea.width > current.width ? (current.minX - fromArea.minX) / (fromArea.width - current.width) : 0.5
            let ry = fromArea.height > current.height ? (current.minY - fromArea.minY) / (fromArea.height - current.height) : 0.5
            let origin = CGPoint(x: toArea.minX + (toArea.width - size.width) * min(1, max(0, rx)),
                                 y: toArea.minY + (toArea.height - size.height) * min(1, max(0, ry)))
            goal = CGRect(origin: origin, size: size).integral
        }
        return windows.setFrame(goal, of: window, area: toArea, duration: duration)
    }
}
