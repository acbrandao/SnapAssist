import Foundation
import SnapAssistCore

/// Built-in and custom layouts, persisted to layouts.json.
final class SnapLayoutManager: ObservableObject {
    static let shared = SnapLayoutManager()

    @Published var layouts: [SnapLayout] { didSet { save() } }
    @Published var activeLayoutID: String? {
        didSet { UserDefaults.standard.set(activeLayoutID, forKey: "activeLayoutID") }
    }

    private let file = "layouts.json"

    private init() {
        var stored = PersistenceManager.shared.load([SnapLayout].self, from: file) ?? []
        // Make sure every built-in exists (keeps user tweaks to ratio/enabled for existing ones).
        for builtIn in SnapLayout.builtIns where !stored.contains(where: { $0.id == builtIn.id }) {
            let insertAt = stored.lastIndex(where: \.isBuiltIn).map { $0 + 1 } ?? 0
            stored.insert(builtIn, at: min(insertAt, stored.count))
        }
        layouts = stored
        activeLayoutID = UserDefaults.standard.string(forKey: "activeLayoutID")
    }

    var enabledLayouts: [SnapLayout] { layouts.filter { $0.isEnabled && !$0.regions.isEmpty } }

    var activeLayout: SnapLayout? { layouts.first { $0.id == activeLayoutID } }

    func addCustom(name: String, regions: [UnitRect]) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        layouts.append(SnapLayout(name: trimmed.isEmpty ? "Custom Layout" : trimmed, kind: .custom, customRegions: regions))
    }

    func delete(_ layout: SnapLayout) {
        guard !layout.isBuiltIn else { return }
        layouts.removeAll { $0.id == layout.id }
    }

    func resetBuiltIn(_ layout: SnapLayout) {
        guard let original = SnapLayout.builtIns.first(where: { $0.id == layout.id }),
              let idx = layouts.firstIndex(where: { $0.id == layout.id }) else { return }
        layouts[idx] = original
    }

    private func save() { PersistenceManager.shared.save(layouts, to: file) }
}
