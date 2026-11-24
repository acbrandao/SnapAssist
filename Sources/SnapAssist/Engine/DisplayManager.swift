import AppKit
import SnapAssistCore

/// A display described in AX (top-left origin) global coordinates.
struct Display: Equatable {
    let id: CGDirectDisplayID
    let name: String
    let frame: CGRect          // full display, AX coordinates
    let visibleFrame: CGRect   // excludes menu bar and Dock, AX coordinates
    let cocoaFrame: CGRect
    let scale: CGFloat
    let isMain: Bool

    func workArea(respectDockAndMenuBar: Bool) -> CGRect {
        respectDockAndMenuBar ? visibleFrame : frame
    }

    static func == (lhs: Display, rhs: Display) -> Bool { lhs.id == rhs.id && lhs.frame == rhs.frame }
}

/// Multi-monitor geometry. Stateless: every query reads `NSScreen.screens`, so display
/// connects, disconnects and rearrangements are picked up automatically.
final class DisplayManager {
    static let shared = DisplayManager()
    private init() {}

    /// Height of the primary display (the one with the menu bar, origin 0,0 in Cocoa space).
    var primaryHeight: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }

    var displays: [Display] {
        let ph = primaryHeight
        return NSScreen.screens.enumerated().map { index, screen in
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            return Display(
                id: id,
                name: screen.localizedName,
                frame: SnapGeometry.flip(screen.frame, primaryHeight: ph),
                visibleFrame: SnapGeometry.flip(screen.visibleFrame, primaryHeight: ph),
                cocoaFrame: screen.frame,
                scale: screen.backingScaleFactor,
                isMain: index == 0
            )
        }
    }

    var mainDisplay: Display? { displays.first }

    func display(for rect: CGRect) -> Display? {
        let all = displays
        guard let idx = SnapGeometry.bestMatch(for: rect, among: all.map(\.frame)) else { return nil }
        return all[idx]
    }

    func display(at point: CGPoint) -> Display? {
        displays.first { $0.frame.contains(point) } ?? display(for: CGRect(origin: point, size: CGSize(width: 1, height: 1)))
    }

    /// Cursor position in AX coordinates.
    var cursorLocation: CGPoint {
        SnapGeometry.flip(NSEvent.mouseLocation, primaryHeight: primaryHeight)
    }

    func displayUnderCursor() -> Display? { display(at: cursorLocation) }

    func display(withID id: UInt32?, name: String?) -> Display? {
        let all = displays
        if let id, let d = all.first(where: { $0.id == id }) { return d }
        if let name, let d = all.first(where: { $0.name == name }) { return d }
        return nil
    }

    /// The nearest display strictly to the left (step -1) or right (step +1), if any.
    func neighbor(of display: Display, horizontalStep step: Int) -> Display? {
        let candidates = displays.filter { d in
            d.id != display.id && (step < 0 ? d.frame.midX < display.frame.midX : d.frame.midX > display.frame.midX)
        }
        return candidates.min { abs($0.frame.midX - display.frame.midX) < abs($1.frame.midX - display.frame.midX) }
    }

    /// Cycles through displays in left-to-right order, wrapping around.
    func cycle(from display: Display, step: Int) -> Display {
        let ordered = displays.sorted { ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY) }
        guard let idx = ordered.firstIndex(where: { $0.id == display.id }), ordered.count > 1 else { return display }
        let next = (idx + step + ordered.count) % ordered.count
        return ordered[next]
    }

    /// Edges of `display` that touch another display (the cursor can cross them, so
    /// drag-to-snap must not treat them as screen edges).
    func sharedEdges(of display: Display) -> Set<ScreenEdge> {
        var result = Set<ScreenEdge>()
        let others = displays.filter { $0.id != display.id }
        let f = display.frame
        for o in others.map(\.frame) {
            let vOverlap = o.minY < f.maxY && o.maxY > f.minY
            let hOverlap = o.minX < f.maxX && o.maxX > f.minX
            if vOverlap && abs(o.maxX - f.minX) < 2 { result.insert(.left) }
            if vOverlap && abs(o.minX - f.maxX) < 2 { result.insert(.right) }
            if hOverlap && abs(o.maxY - f.minY) < 2 { result.insert(.top) }
            if hOverlap && abs(o.minY - f.maxY) < 2 { result.insert(.bottom) }
        }
        return result
    }

    func toCocoa(_ axRect: CGRect) -> CGRect { SnapGeometry.flip(axRect, primaryHeight: primaryHeight) }
}
