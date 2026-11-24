import Foundation

public enum LayoutKind: String, Codable, CaseIterable {
    case columns2       // two columns, split at `ratio`
    case rows2          // two rows, split at `ratio`
    case columns3       // three equal columns
    case quadrants      // 2 × 2 grid, column split at `ratio`
    case mainStack2     // main window left (`ratio` wide) + two stacked on the right
    case mainStack3     // main window left (`ratio` wide) + three stacked on the right
    case custom         // user-defined regions
}

/// A multi-region layout shown in the Snap Layout selector.
public struct SnapLayout: Codable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var kind: LayoutKind
    public var ratio: Double
    public var isBuiltIn: Bool
    public var isEnabled: Bool
    public var customRegions: [UnitRect]

    public init(id: String = UUID().uuidString, name: String, kind: LayoutKind, ratio: Double = 0.5,
                isBuiltIn: Bool = false, isEnabled: Bool = true, customRegions: [UnitRect] = []) {
        self.id = id
        self.name = name
        self.kind = kind
        self.ratio = ratio
        self.isBuiltIn = isBuiltIn
        self.isEnabled = isEnabled
        self.customRegions = customRegions
    }

    public var supportsRatio: Bool {
        switch kind {
        case .columns2, .rows2, .quadrants, .mainStack2, .mainStack3: return true
        case .columns3, .custom: return false
        }
    }

    /// Regions in reading order (top-left first).
    public var regions: [UnitRect] {
        let r = min(0.85, max(0.15, ratio))
        switch kind {
        case .columns2:
            return [UnitRect(x: 0, y: 0, width: r, height: 1), UnitRect(x: r, y: 0, width: 1 - r, height: 1)]
        case .rows2:
            return [UnitRect(x: 0, y: 0, width: 1, height: r), UnitRect(x: 0, y: r, width: 1, height: 1 - r)]
        case .columns3:
            let t = 1.0 / 3.0
            return [UnitRect(x: 0, y: 0, width: t, height: 1),
                    UnitRect(x: t, y: 0, width: t, height: 1),
                    UnitRect(x: 2 * t, y: 0, width: t, height: 1)]
        case .quadrants:
            return [UnitRect(x: 0, y: 0, width: r, height: 0.5), UnitRect(x: r, y: 0, width: 1 - r, height: 0.5),
                    UnitRect(x: 0, y: 0.5, width: r, height: 0.5), UnitRect(x: r, y: 0.5, width: 1 - r, height: 0.5)]
        case .mainStack2:
            return [UnitRect(x: 0, y: 0, width: r, height: 1),
                    UnitRect(x: r, y: 0, width: 1 - r, height: 0.5),
                    UnitRect(x: r, y: 0.5, width: 1 - r, height: 0.5)]
        case .mainStack3:
            let t = 1.0 / 3.0
            return [UnitRect(x: 0, y: 0, width: r, height: 1),
                    UnitRect(x: r, y: 0, width: 1 - r, height: t),
                    UnitRect(x: r, y: t, width: 1 - r, height: t),
                    UnitRect(x: r, y: 2 * t, width: 1 - r, height: t)]
        case .custom:
            return customRegions.filter(\.isValid)
        }
    }

    public static let builtIns: [SnapLayout] = [
        SnapLayout(id: "builtin.two-columns", name: "Two Columns", kind: .columns2, ratio: 0.5, isBuiltIn: true),
        SnapLayout(id: "builtin.two-rows", name: "Two Rows", kind: .rows2, ratio: 0.5, isBuiltIn: true),
        SnapLayout(id: "builtin.split-60-40", name: "60 / 40", kind: .columns2, ratio: 0.6, isBuiltIn: true),
        SnapLayout(id: "builtin.split-40-60", name: "40 / 60", kind: .columns2, ratio: 0.4, isBuiltIn: true),
        SnapLayout(id: "builtin.three-columns", name: "Three Columns", kind: .columns3, isBuiltIn: true),
        SnapLayout(id: "builtin.quadrants", name: "Quadrants", kind: .quadrants, ratio: 0.5, isBuiltIn: true),
        SnapLayout(id: "builtin.main-plus-two", name: "Main + Two", kind: .mainStack2, ratio: 0.5, isBuiltIn: true),
        SnapLayout(id: "builtin.main-plus-three", name: "Main + Three", kind: .mainStack3, ratio: 0.5, isBuiltIn: true),
    ]

    /// Builds the regions of a simple grid, optionally with the first column spanning all rows.
    public static func gridRegions(columns: Int, rows: Int, spanFirstColumn: Bool) -> [UnitRect] {
        let cols = max(1, min(6, columns)), rws = max(1, min(6, rows))
        let w = 1.0 / Double(cols), h = 1.0 / Double(rws)
        var result: [UnitRect] = []
        if spanFirstColumn && cols > 1 {
            result.append(UnitRect(x: 0, y: 0, width: w, height: 1))
            for row in 0..<rws {
                for col in 1..<cols {
                    result.append(UnitRect(x: Double(col) * w, y: Double(row) * h, width: w, height: h))
                }
            }
        } else {
            for row in 0..<rws {
                for col in 0..<cols {
                    result.append(UnitRect(x: Double(col) * w, y: Double(row) * h, width: w, height: h))
                }
            }
        }
        return result
    }
}
