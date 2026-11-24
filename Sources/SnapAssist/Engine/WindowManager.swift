import AppKit
import ApplicationServices
import SnapAssistCore

enum SnapResult: Equatable {
    case success(CGRect)
    /// The app constrained the window (e.g. minimum size); SnapAssist kept it on-screen.
    case adjusted(CGRect)
    case failed(String)

    var isSuccess: Bool {
        if case .failed = self { return false }
        return true
    }
}

/// Applies frames to windows through Accessibility, optionally animated, and remembers
/// each window's pre-snap frame so it can be restored.
final class WindowManager {
    static let shared = WindowManager()
    private init() {}

    private var originals: [WindowElement: CGRect] = [:]
    private var lastApplied: [WindowElement: CGRect] = [:]
    private var animation: Timer?

    // MARK: Restore bookkeeping

    func originalFrame(for window: WindowElement) -> CGRect? { originals[window] }
    func lastSnappedFrame(for window: WindowElement) -> CGRect? { lastApplied[window] }

    func forget(_ window: WindowElement) {
        originals[window] = nil
        lastApplied[window] = nil
    }

    /// Saves the window's current frame as its "original", unless it is still sitting in
    /// a position SnapAssist put it in (so repeated snaps restore to the true original).
    private func rememberOriginal(of window: WindowElement, current: CGRect) {
        if let last = lastApplied[window], SnapGeometry.approximatelyEqual(last, current, tolerance: 6), originals[window] != nil {
            return
        }
        originals[window] = current
        pruneIfNeeded()
    }

    private func pruneIfNeeded() {
        guard originals.count > 150 else { return }
        for w in Array(originals.keys) where !w.isAlive {
            originals[w] = nil
            lastApplied[w] = nil
        }
    }

    // MARK: Applying frames

    /// Moves/resizes `window` to `target`.
    /// - Parameters:
    ///   - area: the working area the window should stay inside if the app enforces a minimum size.
    ///   - remember: record the pre-snap frame for "Restore".
    ///   - duration: animation duration in seconds (0 = instant). Animated calls report via `completion`.
    @discardableResult
    func setFrame(_ target: CGRect, of window: WindowElement, area: CGRect?, remember: Bool = true,
                  duration: Double = 0, completion: ((SnapResult) -> Void)? = nil) -> SnapResult {
        animation?.invalidate()
        animation = nil

        guard let current = window.frame else {
            let r = SnapResult.failed(AXHelpers.describe(window.isAlive ? .cannotComplete : .invalidUIElement))
            completion?(r)
            return r
        }
        if !window.isMovable {
            let r = SnapResult.failed("\(window.appName) doesn't allow its windows to be moved")
            completion?(r)
            return r
        }

        var goal = target
        if !window.isResizable {
            // Fixed-size windows (e.g. some dialogs and System Settings panes): center them in the region.
            goal = SnapGeometry.centered(size: current.size, in: target)
            if let area { goal = SnapGeometry.clamp(goal, into: area) }
        }
        if remember { rememberOriginal(of: window, current: current) }

        if duration > 0.01 && !SnapGeometry.approximatelyEqual(current, goal, tolerance: 1) {
            animate(window, from: current, to: goal, area: area, duration: duration, completion: completion)
            return .success(goal)
        }
        let result = applyNow(goal, to: window, area: area)
        if result.isSuccess, case let .success(f) = result { lastApplied[window] = f }
        if case let .adjusted(f) = result { lastApplied[window] = f }
        completion?(result)
        return result
    }

    private func applyNow(_ goal: CGRect, to window: WindowElement, area: CGRect?) -> SnapResult {
        let appElement = AXUIElementCreateApplication(window.pid)
        // Apps with "enhanced user interface" enabled (set by assistive tech) animate every AX
        // change, which makes snapping slow and inaccurate. Disable it for the duration.
        let enhancedKey = "AXEnhancedUserInterface" as CFString
        let enhanced = (AXHelpers.attribute(appElement, "AXEnhancedUserInterface") as? Bool) ?? false
        if enhanced { AXUIElementSetAttributeValue(appElement, enhancedKey, kCFBooleanFalse) }
        defer { if enhanced { AXUIElementSetAttributeValue(appElement, enhancedKey, kCFBooleanTrue) } }

        let resizable = window.isResizable
        // size → position → size: the first resize lets the window fit on the destination
        // display, the final resize applies the exact size once the window is in place.
        if resizable { window.setSize(goal.size) }
        let posError = window.setPosition(goal.origin)
        if resizable { window.setSize(goal.size) }

        if posError != .success && posError != .cannotComplete {
            return .failed(AXHelpers.describe(posError))
        }
        guard var actual = window.frame else { return .failed(AXHelpers.describe(.cannotComplete)) }
        if SnapGeometry.approximatelyEqual(actual, goal, tolerance: 2) { return .success(actual) }

        // The app didn't honour the request exactly (minimum size, size increments, or a slow
        // app). Retry the position once, then keep the window inside the working area.
        if abs(actual.minX - goal.minX) > 2 || abs(actual.minY - goal.minY) > 2 {
            window.setPosition(goal.origin)
            actual = window.frame ?? actual
        }
        // Apps that size in steps (Terminal's character cells, some editors) can round *up*
        // past the region, overlapping neighbours or spilling off-screen. Ask once for a size
        // reduced by the overshoot so the step rounding lands inside the region.
        if resizable, actual.width > goal.width + 1 || actual.height > goal.height + 1 {
            let over = CGSize(width: max(0, actual.width - goal.width), height: max(0, actual.height - goal.height))
            window.setSize(CGSize(width: goal.width - over.width, height: goal.height - over.height))
            if let retried = window.frame,
               retried.width <= actual.width, retried.height <= actual.height {
                actual = retried
            } else {
                window.setSize(actual.size)
            }
            if abs(actual.minX - goal.minX) > 1 || abs(actual.minY - goal.minY) > 1 {
                window.setPosition(goal.origin)
                actual = window.frame ?? actual
            }
        }
        if let area, !area.insetBy(dx: -2, dy: -2).contains(actual) {
            let fixed = SnapGeometry.clamp(actual, into: area)
            window.setPosition(fixed.origin)
            actual = window.frame ?? fixed
        }
        if SnapGeometry.approximatelyEqual(actual, goal, tolerance: 2) { return .success(actual) }
        return .adjusted(actual)
    }

    private func animate(_ window: WindowElement, from start: CGRect, to goal: CGRect, area: CGRect?,
                         duration: Double, completion: ((SnapResult) -> Void)?) {
        let startTime = CACurrentMediaTime()
        let resizable = window.isResizable
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let t = min(1, (CACurrentMediaTime() - startTime) / duration)
            if t >= 1 {
                timer.invalidate()
                if self.animation === timer { self.animation = nil }
                let result = self.applyNow(goal, to: window, area: area)
                if case let .success(f) = result { self.lastApplied[window] = f }
                if case let .adjusted(f) = result { self.lastApplied[window] = f }
                completion?(result)
                return
            }
            let e = 1 - pow(1 - t, 3) // ease-out cubic
            func lerp(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * CGFloat(e) }
            window.setPosition(CGPoint(x: lerp(start.minX, goal.minX), y: lerp(start.minY, goal.minY)))
            if resizable { window.setSize(CGSize(width: lerp(start.width, goal.width), height: lerp(start.height, goal.height))) }
        }
        animation = timer
        RunLoop.main.add(timer, forMode: .common)
    }
}
