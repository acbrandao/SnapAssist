import Foundation

/// Every operation that can be bound to a global keyboard shortcut.
public enum SnapAction: String, CaseIterable, Codable, Identifiable {
    case maximize
    case restore
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case center
    case leftThird
    case centerThird
    case rightThird
    case leftTwoThirds
    case rightTwoThirds
    case nextDisplay
    case previousDisplay
    case tileWindows
    case showLayoutSelector
    case toggleEnabled

    public var id: String { rawValue }

    public enum Category: String, CaseIterable {
        case basic = "Halves & Maximize"
        case quadrants = "Quadrants"
        case thirds = "Thirds"
        case displays = "Displays"
        case arrange = "Arrange Windows"
        case app = "SnapAssist"
    }

    public var category: Category {
        switch self {
        case .maximize, .restore, .leftHalf, .rightHalf, .topHalf, .bottomHalf, .center: return .basic
        case .topLeft, .topRight, .bottomLeft, .bottomRight: return .quadrants
        case .leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds: return .thirds
        case .nextDisplay, .previousDisplay: return .displays
        case .tileWindows: return .arrange
        case .showLayoutSelector, .toggleEnabled: return .app
        }
    }

    public var title: String {
        switch self {
        case .maximize: return "Maximize"
        case .restore: return "Restore Previous Size"
        case .leftHalf: return "Left Half"
        case .rightHalf: return "Right Half"
        case .topHalf: return "Top Half"
        case .bottomHalf: return "Bottom Half"
        case .topLeft: return "Top-Left Quadrant"
        case .topRight: return "Top-Right Quadrant"
        case .bottomLeft: return "Bottom-Left Quadrant"
        case .bottomRight: return "Bottom-Right Quadrant"
        case .center: return "Center Window"
        case .leftThird: return "Left Third"
        case .centerThird: return "Center Third"
        case .rightThird: return "Right Third"
        case .leftTwoThirds: return "Left Two-Thirds"
        case .rightTwoThirds: return "Right Two-Thirds"
        case .nextDisplay: return "Move to Next Display"
        case .previousDisplay: return "Move to Previous Display"
        case .tileWindows: return "Tile Windows"
        case .showLayoutSelector: return "Open Snap Layouts"
        case .toggleEnabled: return "Enable / Disable SnapAssist"
        }
    }

    public var symbolName: String {
        switch self {
        case .maximize: return "macwindow"
        case .restore: return "arrow.uturn.backward"
        case .leftHalf: return "rectangle.lefthalf.filled"
        case .rightHalf: return "rectangle.righthalf.filled"
        case .topHalf: return "rectangle.tophalf.filled"
        case .bottomHalf: return "rectangle.bottomhalf.filled"
        case .topLeft: return "rectangle.inset.topleft.filled"
        case .topRight: return "rectangle.inset.topright.filled"
        case .bottomLeft: return "rectangle.inset.bottomleft.filled"
        case .bottomRight: return "rectangle.inset.bottomright.filled"
        case .center: return "rectangle.center.inset.filled"
        case .leftThird: return "rectangle.leadingthird.inset.filled"
        case .centerThird: return "rectangle.split.3x1"
        case .rightThird: return "rectangle.trailingthird.inset.filled"
        case .leftTwoThirds: return "rectangle.leadinghalf.inset.filled"
        case .rightTwoThirds: return "rectangle.trailinghalf.inset.filled"
        case .nextDisplay: return "arrow.right.to.line"
        case .previousDisplay: return "arrow.left.to.line"
        case .tileWindows: return "rectangle.split.2x2"
        case .showLayoutSelector: return "square.grid.2x2"
        case .toggleEnabled: return "power"
        }
    }

    /// Target region for actions that map directly onto a fraction of the screen.
    public var unitRect: UnitRect? {
        let third = 1.0 / 3.0
        switch self {
        case .maximize: return .full
        case .leftHalf: return UnitRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return UnitRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .topHalf: return UnitRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottomHalf: return UnitRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .topLeft: return UnitRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return UnitRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return UnitRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return UnitRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .leftThird: return UnitRect(x: 0, y: 0, width: third, height: 1)
        case .centerThird: return UnitRect(x: third, y: 0, width: third, height: 1)
        case .rightThird: return UnitRect(x: 2 * third, y: 0, width: third, height: 1)
        case .leftTwoThirds: return UnitRect(x: 0, y: 0, width: 2 * third, height: 1)
        case .rightTwoThirds: return UnitRect(x: third, y: 0, width: 2 * third, height: 1)
        case .restore, .center, .nextDisplay, .previousDisplay, .tileWindows, .showLayoutSelector, .toggleEnabled:
            return nil
        }
    }

    /// Actions that move/resize a window (as opposed to app-level commands).
    public var isWindowAction: Bool { category != .app }
}
