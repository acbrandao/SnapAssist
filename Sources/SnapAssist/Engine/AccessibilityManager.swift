import AppKit
import ApplicationServices

/// Tracks the Accessibility (TCC) permission that window management requires.
final class AccessibilityManager: ObservableObject {
    static let shared = AccessibilityManager()

    @Published private(set) var isTrusted: Bool = AXIsProcessTrusted()
    private var pollTimer: Timer?

    private init() {
        // Posted system-wide whenever any app's Accessibility permission changes.
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self?.refresh() }
        }
        updatePolling()
    }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted { isTrusted = trusted }
        updatePolling()
    }

    /// Only polls (every 2 s) while permission is missing, so it notices the grant even if
    /// the distributed notification is not delivered. Stops as soon as access is granted.
    private func updatePolling() {
        if isTrusted {
            pollTimer?.invalidate()
            pollTimer = nil
        } else if pollTimer == nil {
            let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
            t.tolerance = 0.5
            RunLoop.main.add(t, forMode: .common)
            pollTimer = t
        }
    }

    /// Shows the system prompt that adds SnapAssist to the Accessibility list.
    func requestAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        updatePolling()
    }

    func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
