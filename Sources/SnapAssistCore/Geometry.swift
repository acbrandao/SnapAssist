import CoreGraphics
import Foundation

/// A rectangle expressed as fractions (0...1) of a screen's working area.
/// Origin is the top-left corner, matching the Accessibility / Core Graphics
/// global coordinate space used for window positioning.
public struct UnitRect: Codable, Hashable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public static let full = UnitRect(x: 0, y: 0, width: 1, height: 1)

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public var isValid: Bool {
        width > 0.01 && height > 0.01 && x >= -0.0001 && y >= -0.0001 && maxX <= 1.0001 && maxY <= 1.0001
    }
}

public struct Insets: Codable, Hashable {
    public var top: Double
    public var left: Double
    public var bottom: Double
    public var right: Double

    public init(top: Double, left: Double, bottom: Double, right: Double) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    public init(all value: Double) {
        self.init(top: value, left: value, bottom: value, right: value)
    }

    public static let zero = Insets(all: 0)
}

public enum ScreenEdge: String, Hashable, CaseIterable {
    case left, right, top, bottom
}

public enum SnapGeometry {
    /// Converts a rect between Cocoa global coordinates (bottom-left origin at the
    /// primary display) and AX/CG global coordinates (top-left origin at the primary
    /// display). The transform is its own inverse.
    public static func flip(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    public static func flip(_ point: CGPoint, primaryHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }

    /// Computes the on-screen frame for a unit rect inside a working area.
    /// `margins` inset the whole area; `gap` is the spacing between adjacent windows
    /// (half of it is applied to every interior edge so neighbours end up `gap` apart).
    public static func frame(for unit: UnitRect, in area: CGRect, margins: Insets = .zero, gap: Double = 0) -> CGRect {
        let inner = CGRect(
            x: area.minX + margins.left,
            y: area.minY + margins.top,
            width: max(0, area.width - margins.left - margins.right),
            height: max(0, area.height - margins.top - margins.bottom)
        )
        let eps = 0.0001
        let half = max(0, gap) / 2
        var minX = Double(inner.minX) + Double(inner.width) * unit.x
        var maxX = Double(inner.minX) + Double(inner.width) * unit.maxX
        var minY = Double(inner.minY) + Double(inner.height) * unit.y
        var maxY = Double(inner.minY) + Double(inner.height) * unit.maxY
        if unit.x > eps { minX += half }
        if unit.maxX < 1 - eps { maxX -= half }
        if unit.y > eps { minY += half }
        if unit.maxY < 1 - eps { maxY -= half }
        // Round edges (not sizes) so adjacent regions never leave a 1px seam.
        let rMinX = minX.rounded(), rMaxX = maxX.rounded()
        let rMinY = minY.rounded(), rMaxY = maxY.rounded()
        return CGRect(x: rMinX, y: rMinY, width: max(1, rMaxX - rMinX), height: max(1, rMaxY - rMinY))
    }

    /// Expresses a frame as a unit rect of `area`, clamped to 0...1.
    public static func unitRect(of frame: CGRect, in area: CGRect) -> UnitRect {
        guard area.width > 0, area.height > 0 else { return .full }
        func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
        let x = clamp(Double((frame.minX - area.minX) / area.width))
        let y = clamp(Double((frame.minY - area.minY) / area.height))
        let maxX = clamp(Double((frame.maxX - area.minX) / area.width))
        let maxY = clamp(Double((frame.maxY - area.minY) / area.height))
        return UnitRect(x: x, y: y, width: max(0.01, maxX - x), height: max(0.01, maxY - y))
    }

    /// Centers a window of `size` in `area`, shrinking it if it does not fit.
    public static func centered(size: CGSize, in area: CGRect) -> CGRect {
        let w = min(size.width, area.width)
        let h = min(size.height, area.height)
        return CGRect(x: (area.midX - w / 2).rounded(), y: (area.midY - h / 2).rounded(), width: w, height: h)
    }

    /// Shifts `frame` so it lies within `area` (only shrinks when larger than the area).
    public static func clamp(_ frame: CGRect, into area: CGRect) -> CGRect {
        var r = frame
        r.size.width = min(r.width, area.width)
        r.size.height = min(r.height, area.height)
        if r.maxX > area.maxX { r.origin.x = area.maxX - r.width }
        if r.minX < area.minX { r.origin.x = area.minX }
        if r.maxY > area.maxY { r.origin.y = area.maxY - r.height }
        if r.minY < area.minY { r.origin.y = area.minY }
        return r
    }

    public static func approximatelyEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 4) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance &&
            abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    /// Index of the area sharing the largest intersection with `rect`; falls back to the
    /// area whose centre is nearest to the rect's centre (e.g. a window entirely off-screen).
    public static func bestMatch(for rect: CGRect, among areas: [CGRect]) -> Int? {
        guard !areas.isEmpty else { return nil }
        var best: Int?
        var bestArea: CGFloat = 0
        for (i, a) in areas.enumerated() {
            let inter = a.intersection(rect)
            if !inter.isNull {
                let size = inter.width * inter.height
                if size > bestArea { bestArea = size; best = i }
            }
        }
        if let best { return best }
        let c = CGPoint(x: rect.midX, y: rect.midY)
        return areas.indices.min { lhs, rhs in
            hypot(areas[lhs].midX - c.x, areas[lhs].midY - c.y) < hypot(areas[rhs].midX - c.x, areas[rhs].midY - c.y)
        }
    }
}
