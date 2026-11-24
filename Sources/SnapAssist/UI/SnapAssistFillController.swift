import AppKit
import SnapAssistCore
import SwiftUI

struct FillCandidate: Identifiable {
    let id = UUID()
    let window: WindowElement
    let appName: String
    let title: String
    let icon: NSImage?
}

final class FillModel: ObservableObject {
    @Published var candidates: [FillCandidate] = []
    @Published var selected: Int = 0
    @Published var regionIndex: Int = 0
    @Published var filled: Set<Int> = []
    let layout: SnapLayout
    var onChoose: ((FillCandidate) -> Void)?
    var onSkip: (() -> Void)?
    var onDone: (() -> Void)?

    init(layout: SnapLayout) { self.layout = layout }

    func handle(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case 53: onDone?(); return true
        case 123, 126: if selected > 0 { selected -= 1 }; return true
        case 124, 125, 48: if selected < candidates.count - 1 { selected += 1 }; return true
        case 36, 76:
            if candidates.indices.contains(selected) { onChoose?(candidates[selected]) }
            return true
        default: return false
        }
    }
}

/// Windows-style Snap Assist: after snapping one window into a layout, offers the other open
/// windows for each remaining region, shown inside that region.
final class SnapAssistFillController {
    static let shared = SnapAssistFillController()
    private init() {}

    private var panel: KeyablePanel?
    private var model: FillModel?
    private var display: Display?
    private var remaining: [Int] = []
    private var placed: [WindowElement] = []

    func start(layout: SnapLayout, filledRegion: Int, window: WindowElement, display: Display) {
        end()
        self.display = display
        placed = [window]
        remaining = layout.regions.indices.filter { $0 != filledRegion }
        let model = FillModel(layout: layout)
        model.filled = [filledRegion]
        model.onChoose = { [weak self] c in self?.choose(c) }
        model.onSkip = { [weak self] in self?.advance() }
        model.onDone = { [weak self] in self?.end() }
        self.model = model
        refreshCandidates()
        guard !(model.candidates.isEmpty) else { end(); return }
        showPanel()
    }

    func end() {
        if let panel { panel.fadeOut() }
        panel = nil
        model = nil
        remaining = []
        placed = []
    }

    private func refreshCandidates() {
        guard let model else { return }
        model.candidates = WindowDetector.shared.visibleWindows(excluding: Set(placed)).prefix(24).compactMap { w in
            guard SnapEngine.shared.isEligible(w, silent: true) else { return nil }
            return FillCandidate(window: w, appName: w.appName, title: w.title, icon: w.app?.icon)
        }
        model.selected = 0
    }

    private func choose(_ candidate: FillCandidate) {
        guard let model, let display, let region = remaining.first else { end(); return }
        let result = SnapEngine.shared.snap(candidate.window, to: model.layout.regions[region], on: display, animated: false)
        SnapEngine.shared.report(result, for: candidate.window)
        candidate.window.raise()
        placed.append(candidate.window)
        model.filled.insert(region)
        advance()
    }

    private func advance() {
        guard !remaining.isEmpty else { end(); return }
        remaining.removeFirst()
        refreshCandidates()
        if remaining.isEmpty || (model?.candidates.isEmpty ?? true) {
            let first = placed.first
            end()
            first?.focus()
            return
        }
        showPanel()
    }

    private func showPanel() {
        guard let model, let display, let region = remaining.first else { return }
        model.regionIndex = region
        let regionFrame = DisplayManager.shared.toCocoa(SnapEngine.shared.frame(for: model.layout.regions[region], on: display))
        let inset = regionFrame.insetBy(dx: 10, dy: 10)
        let size = NSSize(width: max(320, min(inset.width, 720)), height: max(240, min(inset.height, 520)))

        if let old = panel {
            old.onResignKey = nil
            old.orderOut(nil)
        }
        let p = KeyablePanel(contentRect: .zero)
        _ = p.setTranslucentContent(FillView(model: model).frame(width: size.width, height: size.height))
        p.keyHandler = { model.handle($0) }
        let origin = NSPoint(x: inset.midX - size.width / 2, y: inset.midY - size.height / 2)
        p.setFrame(NSRect(origin: origin, size: size), display: true)
        p.onResignKey = { [weak self, weak p] in
            // Clicking elsewhere ends Snap Assist (but not when we replace the panel ourselves).
            guard let self, let p, self.panel === p else { return }
            self.end()
        }
        panel = p
        p.fadeIn()
    }
}

struct FillView: View {
    @ObservedObject var model: FillModel
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                LayoutThumbnail(regions: model.layout.regions, highlighted: model.regionIndex, filled: model.filled,
                                accent: settings.accent.color, spacing: 2, cornerRadius: 2)
                    .frame(width: 54, height: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Snap Assist").font(.system(size: 13, weight: .semibold))
                    Text("Choose a window for this area").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Skip") { model.onSkip?() }
                Button("Done") { model.onDone?() }.keyboardShortcut(.cancelAction)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130, maximum: 180), spacing: 10)], spacing: 10) {
                    ForEach(Array(model.candidates.enumerated()), id: \.element.id) { index, c in
                        tile(c, selected: index == model.selected)
                            .onHover { if $0 { model.selected = index } }
                            .onTapGesture { model.onChoose?(c) }
                    }
                }
                .padding(2)
            }
        }
        .padding(14)
    }

    private func tile(_ c: FillCandidate, selected: Bool) -> some View {
        VStack(spacing: 6) {
            if let icon = c.icon {
                Image(nsImage: icon).resizable().frame(width: 44, height: 44)
            }
            Text(c.appName).font(.system(size: 11, weight: .semibold)).lineLimit(1)
            Text(c.title.isEmpty ? " " : c.title).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 104)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(selected ? settings.accent.color.opacity(0.18) : Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(selected ? settings.accent.color : .clear, lineWidth: 1.5))
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.1), value: selected)
    }
}
