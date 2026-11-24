import AppKit
import ApplicationServices

/// Finds the windows SnapAssist acts on. Event-driven: the only state it keeps is the
/// last non-SnapAssist app that was activated (updated from NSWorkspace notifications).
final class WindowDetector {
    static let shared = WindowDetector()

    private let ownPID = ProcessInfo.processInfo.processIdentifier
    private(set) var lastExternalApp: NSRunningApplication?

    private init() {
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ownPID {
            lastExternalApp = front
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != self.ownPID else { return }
            self.lastExternalApp = app
        }
    }

    /// The application whose window keyboard actions should target.
    var targetApp: NSRunningApplication? {
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ownPID {
            return front
        }
        if let last = lastExternalApp, !last.isTerminated { return last }
        return nil
    }

    /// The focused window of the target application.
    func focusedWindow() -> WindowElement? {
        guard let app = targetApp else { return nil }
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let el = AXHelpers.element(AXHelpers.attribute(appElement, attribute)) {
                let w = WindowElement(element: el, pid: pid)
                if w.role == (kAXWindowRole as String) { return w }
            }
        }
        return windows(forPID: pid).first
    }

    /// Standard, non-minimized windows of an application (current Space only, as AX reports them).
    func windows(forPID pid: pid_t, includeMinimized: Bool = false) -> [WindowElement] {
        let appElement = AXUIElementCreateApplication(pid)
        return AXHelpers.elements(AXHelpers.attribute(appElement, kAXWindowsAttribute))
            .map { WindowElement(element: $0, pid: pid) }
            .filter { $0.isStandardWindow && (includeMinimized || !$0.isMinimized) }
    }

    /// All visible standard windows on the current Space, ordered front-to-back.
    /// Ordering comes from the window server list (pid + bounds only, so no Screen
    /// Recording permission is required); window details come from Accessibility.
    func visibleWindows(excluding excluded: Set<WindowElement> = []) -> [WindowElement] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }

        struct Entry { let pid: pid_t; let bounds: CGRect }
        var entries: [Entry] = []
        var pidOrder: [pid_t] = []
        for item in info {
            guard (item[kCGWindowLayer as String] as? Int) == 0,
                  let pid = item[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
                  let boundsDict = item[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width > 40, bounds.height > 40 else { continue }
            entries.append(Entry(pid: pid, bounds: bounds))
            if !pidOrder.contains(pid) { pidOrder.append(pid) }
        }

        var ranked: [(index: Int, window: WindowElement)] = []
        for pid in pidOrder {
            guard let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular else { continue }
            var used = Set<Int>()
            for window in windows(forPID: pid) where !excluded.contains(window) {
                guard let frame = window.frame else { continue }
                if let idx = entries.indices.first(where: { !used.contains($0) && entries[$0].pid == pid &&
                    abs(entries[$0].bounds.minX - frame.minX) < 3 && abs(entries[$0].bounds.minY - frame.minY) < 3 &&
                    abs(entries[$0].bounds.width - frame.width) < 3 && abs(entries[$0].bounds.height - frame.height) < 3 }) {
                    used.insert(idx)
                    ranked.append((idx, window))
                }
            }
        }
        return ranked.sorted { $0.index < $1.index }.map(\.window)
    }

    /// The window under a point (AX coordinates), via Accessibility hit-testing.
    func window(at point: CGPoint) -> WindowElement? {
        let systemWide = AXUIElementCreateSystemWide()
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &hit) == .success,
              var element = hit else { return nil }
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        guard pid != ownPID else { return nil }

        for _ in 0..<12 {
            if (AXHelpers.attribute(element, kAXRoleAttribute) as? String) == (kAXWindowRole as String) {
                return WindowElement(element: element, pid: pid)
            }
            if let win = AXHelpers.element(AXHelpers.attribute(element, kAXWindowAttribute)) {
                return WindowElement(element: win, pid: pid)
            }
            guard let parent = AXHelpers.element(AXHelpers.attribute(element, kAXParentAttribute)) else { break }
            element = parent
        }
        return nil
    }
}
