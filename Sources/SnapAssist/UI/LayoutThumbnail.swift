import SnapAssistCore
import SwiftUI

/// Miniature diagram of a layout. Each region can be hovered and clicked individually.
struct LayoutThumbnail: View {
    let regions: [UnitRect]
    var highlighted: Int? = nil
    var filled: Set<Int> = []
    var accent: Color = .accentColor
    var spacing: CGFloat = 3
    var cornerRadius: CGFloat = 4
    var interactive: Bool = false
    var onHover: ((Int?) -> Void)? = nil
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(Array(regions.enumerated()), id: \.offset) { index, r in
                    let w = max(0, r.width * geo.size.width - spacing)
                    let h = max(0, r.height * geo.size.height - spacing)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(fill(for: index))
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(Color.primary.opacity(highlighted == index ? 0 : 0.12), lineWidth: 0.5)
                        )
                        .frame(width: w, height: h)
                        .offset(x: r.x * geo.size.width + spacing / 2, y: r.y * geo.size.height + spacing / 2)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            guard interactive else { return }
                            onHover?(inside ? index : nil)
                        }
                        .onTapGesture { if interactive { onTap?(index) } }
                }
            }
        }
        .animation(.easeOut(duration: 0.12), value: highlighted)
    }

    private func fill(for index: Int) -> Color {
        if highlighted == index { return accent }
        if filled.contains(index) { return accent.opacity(0.35) }
        return Color.primary.opacity(0.14)
    }
}
