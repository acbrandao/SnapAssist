import AppKit
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case general, shortcuts, layouts, groups, mouse, displays, appearance, permissions, about
    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .shortcuts: return "Keyboard Shortcuts"
        case .layouts: return "Snap Layouts"
        case .groups: return "Snap Groups"
        case .mouse: return "Mouse Behavior"
        case .displays: return "Displays"
        case .appearance: return "Appearance"
        case .permissions: return "Permissions"
        case .about: return "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .shortcuts: return "keyboard"
        case .layouts: return "square.grid.2x2"
        case .groups: return "rectangle.3.group"
        case .mouse: return "cursorarrow.motionlines"
        case .displays: return "display.2"
        case .appearance: return "paintpalette"
        case .permissions: return "lock.shield"
        case .about: return "info.circle"
        }
    }
}

final class SettingsNavigation: ObservableObject {
    @Published var selection: SettingsSection? = .general
}

/// Owns the settings window. Uses a plain NSWindow so it can be opened reliably from a
/// menu-bar-only (accessory) app and brought to the front.
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    let navigation = SettingsNavigation()
    private var window: NSWindow?

    func show(section: SettingsSection? = nil) {
        if let section { navigation.selection = section }
        if window == nil {
            let hosting = NSHostingController(
                rootView: SettingsView(navigation: navigation)
                    .frame(minWidth: 700, idealWidth: 820, maxWidth: .infinity,
                           minHeight: 460, idealHeight: 580, maxHeight: .infinity)
            )
            // Don't let SwiftUI's content size drive the window size. With wrapping text
            // (fixedSize vertical) that creates a resize → re-layout → resize loop that pins
            // the main thread at 100% CPU.
            hosting.sizingOptions = []
            let w = NSWindow(contentViewController: hosting)
            w.title = "SnapAssist Settings"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.toolbarStyle = .unified
            w.setContentSize(NSSize(width: 820, height: 580))
            w.minSize = NSSize(width: 700, height: 460)
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            w.setFrameAutosaveName("SnapAssistSettings")
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        AccessibilityManager.shared.refresh()
        AppModel.shared.refreshLaunchAtLogin()
    }

    func windowWillClose(_ notification: Notification) {
        // Stay a menu-bar-only app; the window is kept for fast reopening.
        AppSettings.shared.hasCompletedOnboarding = true
    }
}
