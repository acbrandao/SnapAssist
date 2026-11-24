import CoreGraphics
import Foundation
import SnapAssistCore

// Lightweight assertion runner for SnapAssistCore. Runs with only the Command
// Line Tools installed (no XCTest needed):  swift run CoreChecks

var failures = 0
var passes = 0

func check(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #file, line: Int = #line) {
    if condition() {
        passes += 1
    } else {
        failures += 1
        print("✗ \(message)  (\((file as NSString).lastPathComponent):\(line))")
    }
}

func eq(_ a: CGRect, _ b: CGRect, _ message: String, line: Int = #line) {
    check(SnapGeometry.approximatelyEqual(a, b, tolerance: 0.5), "\(message): got \(a), expected \(b)", line: line)
}

// MARK: Coordinate conversion

let primaryHeight: CGFloat = 1117
let cocoaRect = CGRect(x: 100, y: 200, width: 300, height: 400)
let axRect = SnapGeometry.flip(cocoaRect, primaryHeight: primaryHeight)
eq(axRect, CGRect(x: 100, y: 517, width: 300, height: 400), "flip cocoa→AX")
eq(SnapGeometry.flip(axRect, primaryHeight: primaryHeight), cocoaRect, "flip is an involution")
// Secondary display above-left of the primary has negative AX coordinates.
let above = SnapGeometry.flip(CGRect(x: -1920, y: 1117, width: 1920, height: 1080), primaryHeight: primaryHeight)
eq(above, CGRect(x: -1920, y: -1080, width: 1920, height: 1080), "negative coordinates for display above-left")

// MARK: Frames for actions

let area = CGRect(x: 0, y: 25, width: 1728, height: 1092)   // visible area below a 25pt menu bar
eq(SnapGeometry.frame(for: SnapAction.maximize.unitRect!, in: area), area, "maximize fills area")
eq(SnapGeometry.frame(for: SnapAction.leftHalf.unitRect!, in: area), CGRect(x: 0, y: 25, width: 864, height: 1092), "left half")
eq(SnapGeometry.frame(for: SnapAction.rightHalf.unitRect!, in: area), CGRect(x: 864, y: 25, width: 864, height: 1092), "right half")
eq(SnapGeometry.frame(for: SnapAction.bottomRight.unitRect!, in: area), CGRect(x: 864, y: 571, width: 864, height: 546), "bottom-right")
eq(SnapGeometry.frame(for: SnapAction.centerThird.unitRect!, in: area), CGRect(x: 576, y: 25, width: 576, height: 1092), "center third")

// Thirds tile without seams or overlap.
let l = SnapGeometry.frame(for: SnapAction.leftThird.unitRect!, in: CGRect(x: 0, y: 0, width: 1000, height: 800))
let c = SnapGeometry.frame(for: SnapAction.centerThird.unitRect!, in: CGRect(x: 0, y: 0, width: 1000, height: 800))
let r = SnapGeometry.frame(for: SnapAction.rightThird.unitRect!, in: CGRect(x: 0, y: 0, width: 1000, height: 800))
check(l.maxX == c.minX && c.maxX == r.minX && r.maxX == 1000, "thirds tile seamlessly: \(l) \(c) \(r)")

// Gaps and margins.
let gapped = SnapGeometry.frame(for: SnapAction.leftHalf.unitRect!, in: CGRect(x: 0, y: 0, width: 1000, height: 800),
                                margins: Insets(all: 10), gap: 8)
eq(gapped, CGRect(x: 10, y: 10, width: 486, height: 780), "left half with margins + gap")
let gappedRight = SnapGeometry.frame(for: SnapAction.rightHalf.unitRect!, in: CGRect(x: 0, y: 0, width: 1000, height: 800),
                                     margins: Insets(all: 10), gap: 8)
check(gappedRight.minX - gapped.maxX == 8, "gap between halves is exactly 8pt")

// Multi-monitor: secondary display to the left with negative X.
let leftDisplay = CGRect(x: -2560, y: -200, width: 2560, height: 1415)
eq(SnapGeometry.frame(for: SnapAction.rightHalf.unitRect!, in: leftDisplay), CGRect(x: -1280, y: -200, width: 1280, height: 1415),
   "right half on a display with negative origin")

// Centering and clamping.
eq(SnapGeometry.centered(size: CGSize(width: 800, height: 600), in: CGRect(x: 0, y: 25, width: 1600, height: 1000)),
   CGRect(x: 400, y: 225, width: 800, height: 600), "center window")
eq(SnapGeometry.centered(size: CGSize(width: 3000, height: 600), in: CGRect(x: 0, y: 0, width: 1600, height: 1000)),
   CGRect(x: 0, y: 200, width: 1600, height: 600), "center shrinks oversized window")
eq(SnapGeometry.clamp(CGRect(x: 1500, y: -50, width: 300, height: 200), into: CGRect(x: 0, y: 0, width: 1600, height: 1000)),
   CGRect(x: 1300, y: 0, width: 300, height: 200), "clamp moves window back on-screen")

// Unit rect round trip.
let u = SnapGeometry.unitRect(of: CGRect(x: 432, y: 298, width: 864, height: 546), in: area)
eq(SnapGeometry.frame(for: u, in: area), CGRect(x: 432, y: 298, width: 864, height: 546), "unitRect round trip")

// Display matching.
let displays = [CGRect(x: 0, y: 0, width: 1728, height: 1117), CGRect(x: 1728, y: -300, width: 2560, height: 1440)]
check(SnapGeometry.bestMatch(for: CGRect(x: 1600, y: 100, width: 600, height: 400), among: displays) == 1, "best match picks larger overlap")
check(SnapGeometry.bestMatch(for: CGRect(x: 9000, y: 9000, width: 10, height: 10), among: displays) == 1, "best match falls back to nearest")

// MARK: Layouts

for layout in SnapLayout.builtIns {
    let regions = layout.regions
    check(!regions.isEmpty, "\(layout.name) has regions")
    let coverage = regions.reduce(0.0) { $0 + $1.width * $1.height }
    check(abs(coverage - 1) < 0.0001, "\(layout.name) covers the screen exactly once (coverage \(coverage))")
    check(regions.allSatisfy(\.isValid), "\(layout.name) regions are valid")
}
check(SnapLayout.builtIns.count == 8, "eight built-in layouts")
let sixty = SnapLayout.builtIns.first { $0.id == "builtin.split-60-40" }!
check(abs(sixty.regions[0].width - 0.6) < 0.0001, "60/40 left region is 60%")
check(SnapLayout.gridRegions(columns: 3, rows: 2, spanFirstColumn: true).count == 5, "grid with spanning first column")
check(SnapLayout.gridRegions(columns: 2, rows: 2, spanFirstColumn: false).count == 4, "2×2 grid")

// Codable round trip.
let data = try! JSONEncoder().encode(SnapLayout.builtIns)
let decoded = try! JSONDecoder().decode([SnapLayout].self, from: data)
check(decoded == SnapLayout.builtIns, "layouts survive JSON round trip")

// MARK: Tile Windows

for n in 1...TileLayout.maxWindows {
    for style in ThreeWindowTiling.allCases {
        let regions = TileLayout.regions(count: n, threeWindowStyle: style)
        check(regions.count == n, "tile \(n) windows (\(style)) gives \(n) regions, got \(regions.count)")
        let coverage = regions.reduce(0.0) { $0 + $1.width * $1.height }
        check(abs(coverage - 1) < 0.0001, "tile \(n) windows (\(style)) covers the screen exactly (\(coverage))")
    }
}
check(TileLayout.regions(count: 2) == [UnitRect(x: 0, y: 0, width: 0.5, height: 1), UnitRect(x: 0.5, y: 0, width: 0.5, height: 1)], "2 windows → 50/50, frontmost left")
check(TileLayout.regions(count: 3, threeWindowStyle: .mainPlusTwo)[0] == UnitRect(x: 0, y: 0, width: 0.5, height: 1), "3 windows main+two: frontmost gets the left half")
check(abs(TileLayout.regions(count: 3, threeWindowStyle: .columns)[0].width - 1.0 / 3.0) < 0.0001, "3 windows columns: thirds")
check(TileLayout.regions(count: 4)[3] == UnitRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5), "4 windows → quadrants")
check(TileLayout.regions(count: 5).filter { $0.y == 0 }.count == 3, "5 windows → 3 on top, 2 below")
check(TileLayout.regions(count: 40).count == TileLayout.maxWindows, "tiling is capped at \(TileLayout.maxWindows) windows")

// MARK: Shortcuts

let defaults = DefaultShortcuts.bindings
check(ShortcutConflicts.duplicates(in: defaults).isEmpty, "default shortcuts have no internal duplicates")
check(defaults.values.allSatisfy(\.isValidGlobalShortcut), "default shortcuts are valid global shortcuts")
check(defaults[.maximize]?.displayString == "⌥⌘↑", "maximize displays as ⌥⌘↑ (\(defaults[.maximize]?.displayString ?? "nil"))")
check(defaults[.rightThird]?.displayString == "⌥⌘8", "right third displays as ⌥⌘8")
check(defaults[.tileWindows]?.displayString == "⌃⌥⌘T", "tile windows defaults to ⌃⌥⌘T")
var dup = defaults
dup[.center] = defaults[.maximize]
check(ShortcutConflicts.duplicates(in: dup)[.center] == [.maximize], "duplicate detected")
check(ShortcutConflicts.issues(for: .leftHalf, in: defaults).contains(.app("Previous tab in Safari, Chrome & Xcode")), "app conflict warning for ⌥⌘←")
check(!KeyCombo(keyCode: KeyCodes.a, modifiers: KeyCombo.shift).isValidGlobalShortcut, "⇧A alone is not a valid global shortcut")
check(KeyCombo(keyCode: 122, modifiers: 0).isValidGlobalShortcut, "F1 alone is valid")

// MARK: Drag zones

let screen = CGRect(x: 0, y: 0, width: 1728, height: 1117)
let detector = DragZoneDetector(edgeThreshold: 6, cornerSize: 80)
check(detector.zone(for: CGPoint(x: 2, y: 500), in: screen) == .left, "left edge")
check(detector.zone(for: CGPoint(x: 1726, y: 500), in: screen) == .right, "right edge")
check(detector.zone(for: CGPoint(x: 800, y: 1), in: screen) == .top, "top edge")
check(detector.zone(for: CGPoint(x: 1, y: 20), in: screen) == .topLeft, "top-left corner")
check(detector.zone(for: CGPoint(x: 1700, y: 1116), in: screen) == .bottomRight, "bottom-right corner")
check(detector.zone(for: CGPoint(x: 40, y: 1116), in: screen) == .bottomLeft, "bottom-left along bottom edge")
check(detector.zone(for: CGPoint(x: 800, y: 1116), in: screen) == nil, "bottom middle does nothing")
check(detector.zone(for: CGPoint(x: 800, y: 500), in: screen) == nil, "middle does nothing")
check(detector.zone(for: CGPoint(x: 1726, y: 500), in: screen, blockedEdges: [.right]) == nil, "shared edge is ignored")

// MARK: Groups

let group = SnapGroup(name: "Dev", members: [
    SnapGroupMember(bundleID: "com.apple.Safari", appName: "Safari", windowTitle: nil, unitRect: SnapAction.leftHalf.unitRect!, displayID: 1, displayName: "Built-in"),
])
let groupData = try! JSONEncoder().encode([group])
check((try? JSONDecoder().decode([SnapGroup].self, from: groupData)) == [group], "groups survive JSON round trip")

print("\(passes) checks passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
