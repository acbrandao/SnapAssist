import CoreGraphics
import Foundation

/// Screen-edge targets for drag-to-snap.
public enum DragZone: String, CaseIterable {
    case left, right, top, topLeft, topRight, bottomLeft, bottomRight

    public var unitRect: UnitRect {
        switch self {
        case .left: return UnitRect(x: 0, y: 0, width: 0.5, height: 1)
        case .right: return UnitRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .top: return .full
        case .topLeft: return UnitRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return UnitRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return UnitRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return UnitRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        }
    }
}

public struct DragZoneDetector {
    /// Distance (points) from an edge that activates snapping.
    public var edgeThreshold: Double
    /// Size (points) of the corner hot areas along each edge.
    public var cornerSize: Double

    public init(edgeThreshold: Double = 6, cornerSize: Double = 80) {
        self.edgeThreshold = edgeThreshold
        self.cornerSize = cornerSize
    }

    /// - Parameters:
    ///   - point: cursor location in AX (top-left origin) coordinates.
    ///   - screen: full frame of the display under the cursor, AX coordinates.
    ///   - blockedEdges: edges shared with an adjacent display (the cursor passes through them).
    public func zone(for point: CGPoint, in screen: CGRect, blockedEdges: Set<ScreenEdge> = []) -> DragZone? {
        guard screen.contains(point) || abs(point.x - screen.maxX) < 1 || abs(point.y - screen.maxY) < 1 else { return nil }
        let t = CGFloat(max(1, edgeThreshold))
        let c = CGFloat(max(t, cornerSize))
        let nearLeft = point.x <= screen.minX + t && !blockedEdges.contains(.left)
        let nearRight = point.x >= screen.maxX - 1 - t && !blockedEdges.contains(.right)
        let nearTop = point.y <= screen.minY + t && !blockedEdges.contains(.top)
        let nearBottom = point.y >= screen.maxY - 1 - t && !blockedEdges.contains(.bottom)
        let inTopBand = point.y <= screen.minY + c
        let inBottomBand = point.y >= screen.maxY - c
        let inLeftBand = point.x <= screen.minX + c
        let inRightBand = point.x >= screen.maxX - c

        if nearLeft {
            if inTopBand { return .topLeft }
            if inBottomBand { return .bottomLeft }
            return .left
        }
        if nearRight {
            if inTopBand { return .topRight }
            if inBottomBand { return .bottomRight }
            return .right
        }
        if nearTop {
            if inLeftBand { return .topLeft }
            if inRightBand { return .topRight }
            return .top
        }
        if nearBottom {
            if inLeftBand { return .bottomLeft }
            if inRightBand { return .bottomRight }
        }
        return nil
    }
}
