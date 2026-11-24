import AppKit
import SnapAssistCore
import SwiftUI

struct RegionRef: Equatable {
    let layoutIndex: Int
    let region: Int
}

final class LayoutSelectorModel: ObservableObject {
    @Published var layouts: [SnapLayout]
    @Published var selectedIndex: Int
    @Published var focusedRegion: Int = 0
    @Published var hovered: RegionRef?
    let appName: String
    let appIcon: NSImage?
    var onPick: ((SnapLayout, Int) -> Void)?
    var onCancel: (() -> Void)?

    static let columns = 4

    init(layouts: [SnapLayout], selectedIndex: Int, appName: String, appIcon: NSImage?) {
        self.layouts = layouts
        self.selectedIndex = selectedIndex
        self.appName = appName
        self.appIcon = appIcon
    }

    func pick(_ layoutIndex: Int, _ region: Int) {
        guard layouts.indices.contains(layoutIndex) else { return }
        let layout = layouts[layoutIndex]
        guard layout.regions.indices.contains(region) else { return }
        onPick?(layout, region)
    }

    /// Keyboard navigation: arrows choose a layout, Tab cycles its regions,
    /// 1–9 pick a region directly, Return snaps, Esc closes.
    func handle(_ event: NSEvent) -> Bool {
        let count = layouts.count
        guard count > 0 else { return false }
        switch Int(event.keyCode) {
        case 53: onCancel?(); return true
        case 123: move(-1); return true
        case 124: move(1); return true
        case 125: move(Self.columns); return true
        case 126: move(-Self.columns); return true
        case 48:
            let n = layouts[selectedIndex].regions.count
            let step = event.modifierFlags.contains(.shift) ? -1 : 1
            focusedRegion = (focusedRegion + step + n) % n
            return true
        case 36, 76, 49: pick(selectedIndex, focusedRegion); return true
        default:
            if let chars = event.charactersIgnoringModifiers, let digit = Int(chars), digit >= 1, digit <= 9 {
                pick(selectedIndex, digit - 1)
                return true
            }
            return false
        }
    }

    private func move(_ delta: Int) {
        let next = selectedIndex + delta
        guard layouts.indices.contains(next) else { return }
        selectedIndex = next
        focusedRegion = 0
    }
}

struct LayoutSelectorView: View {
    @ObservedObject var model: LayoutSelectorModel
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                if let icon = model.appIcon {
                    Image(nsImage: icon).resizable().frame(width: 22, height: 22)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Snap Layouts").font(.system(size: 13, weight: .semibold))
                    Text(model.appName).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(118), spacing: 10),
                                     count: min(LayoutSelectorModel.columns, max(1, model.layouts.count))),
                      spacing: 10) {
                ForEach(Array(model.layouts.enumerated()), id: \.element.id) { index, layout in
                    card(index: index, layout: layout)
                }
            }

            Text("←→↑↓ choose layout  ·  ⇥ zone  ·  1–9 pick zone  ·  ↩ snap  ·  esc close")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
    }

    private func card(index: Int, layout: SnapLayout) -> some View {
        let isSelected = index == model.selectedIndex
        let highlighted: Int? = {
            if let h = model.hovered, h.layoutIndex == index { return h.region }
            return isSelected && model.hovered == nil ? model.focusedRegion : nil
        }()
        return VStack(spacing: 6) {
            LayoutThumbnail(regions: layout.regions, highlighted: highlighted, accent: settings.accent.color,
                            interactive: true,
                            onHover: { region in
                                if let region {
                                    model.hovered = RegionRef(layoutIndex: index, region: region)
                                    model.selectedIndex = index
                                } else if model.hovered?.layoutIndex == index {
                                    model.hovered = nil
                                }
                            },
                            onTap: { region in model.pick(index, region) })
                .frame(width: 102, height: 64)
            Text(layout.name)
                .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .lineLimit(1)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? settings.accent.color.opacity(0.12) : Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? settings.accent.color.opacity(0.7) : .clear, lineWidth: 1.5)
        )
        .scaleEffect(isSelected ? 1.03 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isSelected)
    }
}
