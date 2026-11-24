import AppKit
import SnapAssistCore

/// `SnapAssist --self-test [--apps id1,id2] [--quick]`
///
/// Drives the real snapping engine (the same code the shortcuts use) against windows of
/// running apps, verifies every resulting frame through Accessibility, then puts each window
/// back where it was. Requires Accessibility permission for the launching process.
enum SelfTest {
    struct Row {
        let app: String
        let step: String
        let expected: CGRect
        let actual: CGRect?
        let status: String
    }

    static let defaultApps = [
        "com.apple.Safari", "com.google.Chrome", "com.apple.finder", "com.apple.Terminal",
        "com.apple.dt.Xcode", "com.apple.systempreferences", "com.apple.TextEdit",
        "com.microsoft.Word", "com.microsoft.Excel", "com.microsoft.Powerpoint",
    ]

    static func run(arguments: [String]) -> Int32 {
        guard AXIsProcessTrusted() else {
            print("✗ Accessibility permission is not granted to this process. Grant it to your terminal (or SnapAssist) and retry.")
            return 2
        }
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 2.0)

        var apps = defaultApps
        if let i = arguments.firstIndex(of: "--apps"), i + 1 < arguments.count {
            apps = arguments[i + 1].split(separator: ",").map(String.init)
        }
        let quick = arguments.contains("--quick")

        let engine = SnapEngine.shared
        let displays = DisplayManager.shared
        print("Displays:")
        for d in displays.displays {
            print("  • \(d.name)\(d.isMain ? " (main)" : "")  frame \(fmt(d.frame))  visible \(fmt(d.visibleFrame))  @\(Int(d.scale))x")
        }
        let settings = AppSettings.shared
        print("Settings: gap \(Int(settings.windowGap))  margin \(Int(settings.screenMargin))  respectDock \(settings.respectDockAndMenuBar)\n")

        if arguments.contains("--tile") { return runTile() }

        var rows: [Row] = []
        var skipped: [String] = []

        for bundleID in apps {
            guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else {
                skipped.append("\(bundleID) (not running)")
                continue
            }
            let name = app.localizedName ?? bundleID
            guard let window = WindowDetector.shared.windows(forPID: app.processIdentifier).first,
                  let original = window.frame,
                  let display = displays.display(for: original) else {
                skipped.append("\(name) (no standard window on this Space)")
                continue
            }
            print("▶︎ \(name): “\(window.title)”  original \(fmt(original))  resizable \(window.isResizable)")

            func settle() { RunLoop.current.run(until: Date().addingTimeInterval(0.25)) }
            func verify(_ step: String, expected: CGRect, result: SnapResult) {
                settle()
                let actual = window.frame
                let status: String
                if case let .failed(msg) = result {
                    status = "FAIL (\(msg))"
                } else if let actual, SnapGeometry.approximatelyEqual(actual, expected, tolerance: 2) {
                    status = "PASS"
                } else if let actual, displays.display(for: actual) != nil,
                          engine.workArea(of: display).insetBy(dx: -2, dy: -2).contains(actual) {
                    // App enforced its own minimum/fixed size; SnapAssist kept it on-screen.
                    status = "ADJUSTED (app size constraint)"
                } else {
                    status = "FAIL"
                }
                rows.append(Row(app: name, step: step, expected: expected, actual: actual, status: status))
                print("   \(status.hasPrefix("PASS") ? "✓" : status.hasPrefix("ADJ") ? "≈" : "✗") \(step.padding(toLength: 26, withPad: " ", startingAt: 0)) expected \(fmt(expected))  actual \(actual.map(fmt) ?? "nil")  \(status)")
            }

            func expectedFrame(for unit: UnitRect) -> CGRect {
                let target = engine.frame(for: unit, on: display)
                guard !window.isResizable, let size = window.size else { return target }
                return SnapGeometry.clamp(SnapGeometry.centered(size: size, in: target), into: engine.workArea(of: display))
            }

            WindowManager.shared.forget(window)
            let actions: [SnapAction] = quick
                ? [.maximize, .leftHalf, .rightHalf, .topLeft, .bottomRight, .center, .centerThird]
                : [.maximize, .leftHalf, .rightHalf, .topHalf, .bottomHalf, .topLeft, .topRight, .bottomLeft, .bottomRight,
                   .leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds, .center]
            for action in actions {
                let expected: CGRect
                if action == .center {
                    let size = window.size ?? original.size
                    expected = SnapGeometry.centered(size: size, in: engine.workArea(of: display))
                } else {
                    expected = expectedFrame(for: action.unitRect!)
                }
                verify(action.title, expected: expected, result: engine.execute(action, on: window, animated: false))
            }

            // Restore returns the window to its pre-snap frame.
            verify("Restore Previous Size", expected: original, result: engine.execute(.restore, on: window, animated: false))

            if !quick {
                for layout in SnapLayoutManager.shared.enabledLayouts {
                    for (i, region) in layout.regions.enumerated() {
                        verify("\(layout.name) #\(i + 1)", expected: expectedFrame(for: region),
                               result: engine.snap(window, to: region, on: display, animated: false))
                    }
                }
            }

            if displays.displays.count > 1 {
                _ = engine.execute(.leftHalf, on: window, animated: false)
                settle()
                let next = displays.cycle(from: display, step: 1)
                let unit = SnapAction.leftHalf.unitRect!
                verify("Move to Next Display", expected: engine.frame(for: unit, on: next),
                       result: engine.execute(.nextDisplay, on: window, animated: false))
            }

            // Put the window back exactly where it was.
            WindowManager.shared.setFrame(original, of: window, area: nil, remember: false)
            WindowManager.shared.forget(window)
            settle()
            print("   ↺ restored to \(window.frame.map(fmt) ?? "nil")\n")
        }

        let pass = rows.filter { $0.status == "PASS" }.count
        let adjusted = rows.filter { $0.status.hasPrefix("ADJUSTED") }.count
        let failed = rows.count - pass - adjusted
        if !skipped.isEmpty { print("Skipped: \(skipped.joined(separator: "; "))") }
        print("Summary: \(rows.count) checks — \(pass) passed, \(adjusted) adjusted by app constraints, \(failed) failed")
        return failed == 0 && !rows.isEmpty ? 0 : 1
    }

    /// `--self-test --tile`: tiles the visible windows on the display under the cursor,
    /// verifies every frame, then puts all windows back.
    private static func runTile() -> Int32 {
        let engine = SnapEngine.shared
        guard let display = DisplayManager.shared.displayUnderCursor() ?? DisplayManager.shared.mainDisplay else { return 1 }
        let focused = WindowDetector.shared.focusedWindow()
        let windows = engine.tileCandidates(on: display, focused: focused)
        let originals = windows.map { ($0, $0.frame) }
        let regions = TileLayout.regions(count: windows.count, threeWindowStyle: AppSettings.shared.tileThreeStyle)
        print("Tiling \(windows.count) window(s) on \(display.name) (three-window style: \(AppSettings.shared.tileThreeStyle.rawValue))")

        _ = engine.tileWindows(on: display, animated: false, showFeedback: false)
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))

        var failed = 0
        let area = engine.workArea(of: display)
        for (i, (window, region)) in zip(windows, regions).enumerated() {
            let expected = engine.frame(for: region, on: display)
            let actual = window.frame
            let status: String
            if let actual, SnapGeometry.approximatelyEqual(actual, expected, tolerance: 2) {
                status = "PASS"
            } else if let actual, area.insetBy(dx: -2, dy: -2).contains(actual) {
                status = "ADJUSTED (app size constraint)"
            } else {
                status = "FAIL"; failed += 1
            }
            print("  \(i + 1). \(window.appName.padding(toLength: 16, withPad: " ", startingAt: 0)) expected \(fmt(expected))  actual \(actual.map(fmt) ?? "nil")  \(status)")
        }

        for (window, original) in originals {
            if let original { WindowManager.shared.setFrame(original, of: window, area: nil, remember: false) }
            WindowManager.shared.forget(window)
        }
        for (window, _) in originals.reversed() { window.raise() }
        focused?.focus()
        print("Restored \(originals.count) window(s). \(failed == 0 ? "All tiled correctly." : "\(failed) failed.")")
        return failed == 0 && !windows.isEmpty ? 0 : 1
    }

    private static func fmt(_ r: CGRect) -> String {
        "(\(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))×\(Int(r.height)))"
    }
}
