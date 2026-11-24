import Foundation

/// How three windows are arranged by "Tile Windows".
public enum ThreeWindowTiling: String, Codable, CaseIterable, Identifiable {
    case columns        // three equal columns
    case mainPlusTwo    // frontmost window on the left half, two stacked on the right
    public var id: String { rawValue }
    public var title: String { self == .columns ? "Three columns" : "Main + two stacked" }
}

/// Regions for automatically tiling N windows, frontmost window first.
public enum TileLayout {
    /// More windows than this are left untouched (regions would get unusably small).
    public static let maxWindows = 16

    public static func regions(count: Int, threeWindowStyle: ThreeWindowTiling = .columns) -> [UnitRect] {
        let n = min(count, maxWindows)
        switch n {
        case ..<1:
            return []
        case 1:
            return [.full]
        case 2:
            return SnapLayout(name: "", kind: .columns2, ratio: 0.5).regions
        case 3:
            return threeWindowStyle == .columns
                ? SnapLayout(name: "", kind: .columns3).regions
                : SnapLayout(name: "", kind: .mainStack2, ratio: 0.5).regions
        case 4:
            return SnapLayout(name: "", kind: .quadrants, ratio: 0.5).regions
        default:
            // Near-square grid; a partially filled last row stretches to the full width.
            let cols = Int(Double(n).squareRoot().rounded(.up))
            let rows = Int((Double(n) / Double(cols)).rounded(.up))
            let h = 1.0 / Double(rows)
            var result: [UnitRect] = []
            for row in 0..<rows {
                let inRow = row < rows - 1 ? cols : n - cols * (rows - 1)
                let w = 1.0 / Double(inRow)
                for col in 0..<inRow {
                    result.append(UnitRect(x: Double(col) * w, y: Double(row) * h, width: w, height: h))
                }
            }
            return result
        }
    }
}
