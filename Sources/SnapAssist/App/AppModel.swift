import AppKit
import Combine
import ServiceManagement
import SnapAssistCore
import UserNotifications

/// Central coordinator: wires settings, permissions, shortcuts and drag-to-snap together
/// and reacts to system events (wake, display changes).
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let settings = AppSettings.shared
    let accessibility = AccessibilityManager.shared
    let shortcuts = KeyboardShortcutManager.shared

    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginNeedsApproval = false

    private var cancellables = Set<AnyCancellable>()
    private var started = false

    private init() {}

    func start() {
        guard !started else { return }
        started = true
        NSApp.setActivationPolicy(.accessory) // menu-bar only, no Dock icon

        // Never let an unresponsive app stall SnapAssist for long.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)
        _ = WindowDetector.shared // start tracking the frontmost app

        let engine = SnapEngine.shared
        engine.onPermissionMissing = { [weak self] in self?.showPermissionHelp() }
        engine.onShowLayoutSelector = { LayoutSelectorController.shared.toggle() }
        shortcuts.handler = { engine.perform($0) }

        // Re-apply whenever something relevant changes.
        settings.objectWillChange
            .merge(with: accessibility.objectWillChange)
            .debounce(for: .milliseconds(50), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.applyState() }
            .store(in: &cancellables)

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleWake()
        }
        ws.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in
            LayoutSelectorController.shared.close()
            SnapAssistFillController.shared.end()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { _ in
            // Displays were added, removed or rearranged: drop overlays positioned for the old geometry.
            LayoutSelectorController.shared.close()
            SnapAssistFillController.shared.end()
        }

        refreshLaunchAtLogin()
        applyState()

        if !accessibility.isTrusted {
            showPermissionHelp()
        } else if !settings.hasCompletedOnboarding {
            settings.hasCompletedOnboarding = true
        }
        if settings.startupNotification { postStartupNotification() }
    }

    /// Pushes current settings into the live subsystems.
    func applyState() {
        NSApp.appearance = settings.appearance.nsAppearance
        if settings.isEnabled {
            shortcuts.register(settings.shortcuts)
        } else {
            // Keep only the enable/disable shortcut alive so the user can turn snapping back on.
            shortcuts.register(settings.shortcuts.filter { $0.key == .toggleEnabled })
            LayoutSelectorController.shared.close()
            SnapAssistFillController.shared.end()
        }
        DragSnapManager.shared.setEnabled(settings.isEnabled && settings.dragSnapEnabled && accessibility.isTrusted)
    }

    private func handleWake() {
        accessibility.refresh()
        shortcuts.register(settings.isEnabled ? settings.shortcuts : settings.shortcuts.filter { $0.key == .toggleEnabled })
        DragSnapManager.shared.reset()
    }

    // MARK: Status

    var iconState: MenuBarIconState {
        if !accessibility.isTrusted { return .permissionRequired }
        return settings.isEnabled ? .active : .disabled
    }

    // MARK: Permissions

    func showPermissionHelp() {
        SettingsWindowController.shared.show(section: .permissions)
    }

    // MARK: Launch at login (ServiceManagement)

    func refreshLaunchAtLogin() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        launchAtLoginNeedsApproval = status == .requiresApproval
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            Toast.show("Launch at login: \(error.localizedDescription)", symbol: "exclamationmark.triangle")
        }
        refreshLaunchAtLogin()
        if launchAtLoginNeedsApproval {
            Toast.show("Approve SnapAssist in System Settings › Login Items", symbol: "person.badge.key")
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    // MARK: Notifications

    private func postStartupNotification() {
        // UserNotifications requires a real app bundle (not `swift run`).
        guard Bundle.main.bundleIdentifier != nil, Bundle.main.bundlePath.hasSuffix(".app") else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "SnapAssist is running"
            let combo = AppSettings.shared.shortcut(for: .showLayoutSelector)?.displayString ?? "the menu bar icon"
            content.body = AppSettings.shared.isEnabled
                ? "Press \(combo) to open Snap Layouts."
                : "Snapping is currently turned off."
            center.add(UNNotificationRequest(identifier: "startup", content: content, trigger: nil))
        }
    }
}
