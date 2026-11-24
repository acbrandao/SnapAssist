import AppKit
import SnapAssistCore

/// Saved multi-window arrangements ("Snap Groups"), persisted to groups.json.
final class SnapGroupManager: ObservableObject {
    static let shared = SnapGroupManager()

    @Published var groups: [SnapGroup] { didSet { save() } }

    private let file = "groups.json"
    private let detector = WindowDetector.shared
    private let displays = DisplayManager.shared
    private var launchObserver: NSObjectProtocol?

    private init() {
        groups = PersistenceManager.shared.load([SnapGroup].self, from: file) ?? []
        launchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            self?.applicationLaunched(app)
        }
    }

    private func save() { PersistenceManager.shared.save(groups, to: file) }

    // MARK: Capture

    /// Captures every visible window on the current Space as a new group.
    @discardableResult
    func captureCurrentArrangement(named name: String) -> SnapGroup? {
        let engine = SnapEngine.shared
        var members: [SnapGroupMember] = []
        for window in detector.visibleWindows().prefix(12) {
            guard let app = window.app, let bundleID = app.bundleIdentifier,
                  let frame = window.frame, let display = displays.display(for: frame) else { continue }
            let unit = SnapGeometry.unitRect(of: frame, in: engine.workArea(of: display))
            members.append(SnapGroupMember(bundleID: bundleID, appName: app.localizedName ?? bundleID,
                                           windowTitle: window.title.isEmpty ? nil : window.title,
                                           unitRect: unit, displayID: display.id, displayName: display.name))
        }
        guard !members.isEmpty else {
            Toast.show("No windows to save", symbol: "rectangle.stack.badge.minus")
            return nil
        }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let group = SnapGroup(name: trimmed.isEmpty ? "Group \(groups.count + 1)" : trimmed, members: members)
        groups.append(group)
        Toast.show("Saved “\(group.name)” (\(members.count) windows)", symbol: "rectangle.stack.badge.plus")
        return group
    }

    func delete(_ group: SnapGroup) { groups.removeAll { $0.id == group.id } }

    func removeMember(_ member: SnapGroupMember, from group: SnapGroup) {
        guard let idx = groups.firstIndex(where: { $0.id == group.id }) else { return }
        groups[idx].members.removeAll { $0.id == member.id }
    }

    func update(_ group: SnapGroup) {
        guard let idx = groups.firstIndex(where: { $0.id == group.id }) else { return }
        groups[idx] = group
    }

    // MARK: Restore

    /// Repositions every window of the group, launching missing apps if the group asks for it.
    func restore(_ group: SnapGroup) {
        guard AccessibilityManager.shared.isTrusted else {
            AppModel.shared.showPermissionHelp()
            return
        }
        var used = Set<WindowElement>()
        var placed: [WindowElement] = []
        var missing: [String] = []

        for member in group.members {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: member.bundleID).first {
                if let w = place(member, appPID: app.processIdentifier, used: &used) { placed.append(w) }
            } else if group.launchMissingApps, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: member.bundleID) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = false
                NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] app, _ in
                    guard let app else { return }
                    DispatchQueue.main.async { self?.waitForWindow(of: app, member: member) }
                }
            } else {
                missing.append(member.appName)
            }
        }
        // Raise in reverse so the first member ends up frontmost.
        for w in placed.reversed() { w.raise() }
        placed.first?.focus()

        if !missing.isEmpty {
            Toast.show("Not running: \(missing.joined(separator: ", "))", symbol: "app.dashed")
        } else {
            Toast.show("Restored “\(group.name)”", symbol: "rectangle.3.group")
        }
    }

    @discardableResult
    private func place(_ member: SnapGroupMember, appPID: pid_t, used: inout Set<WindowElement>) -> WindowElement? {
        let candidates = detector.windows(forPID: appPID, includeMinimized: true).filter { !used.contains($0) }
        let window = candidates.first { member.windowTitle != nil && $0.title == member.windowTitle } ?? candidates.first
        guard let window else { return nil }
        used.insert(window)
        if window.isMinimized { window.setMinimized(false) }
        let display = displays.display(withID: member.displayID, name: member.displayName) ?? displays.mainDisplay
        guard let display else { return nil }
        let area = SnapEngine.shared.workArea(of: display)
        // Groups store the exact captured geometry, so no extra gaps are applied.
        let target = SnapGeometry.frame(for: member.unitRect, in: area)
        WindowManager.shared.setFrame(target, of: window, area: area)
        return window
    }

    /// Retries (bounded) until a freshly launched app has opened its first window.
    private func waitForWindow(of app: NSRunningApplication, member: SnapGroupMember, attempt: Int = 0) {
        guard attempt < 20, !app.isTerminated else { return }
        var used = Set<WindowElement>()
        if place(member, appPID: app.processIdentifier, used: &used) != nil { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.waitForWindow(of: app, member: member, attempt: attempt + 1)
        }
    }

    private func applicationLaunched(_ app: NSRunningApplication) {
        guard AppSettings.shared.isEnabled, AccessibilityManager.shared.isTrusted,
              let bundleID = app.bundleIdentifier else { return }
        for group in groups where group.autoRestore {
            if let member = group.members.first(where: { $0.bundleID == bundleID }) {
                waitForWindow(of: app, member: member)
                return
            }
        }
    }
}
