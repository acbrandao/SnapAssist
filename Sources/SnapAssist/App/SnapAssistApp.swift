import AppKit
import SwiftUI

/// Process entry point. `--self-test` runs the engine against real windows and exits;
/// otherwise the SwiftUI menu bar app starts.
@main
enum Entry {
    static func main() {
        if CommandLine.arguments.contains("--self-test") {
            _ = NSApplication.shared
            exit(SelfTest.run(arguments: CommandLine.arguments))
        }
        SnapAssistApp.main()
    }
}

struct SnapAssistApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var settings = AppSettings.shared

    var body: some Scene {
        // The status item writes its visibility back through this binding (via KVO) on every
        // update. Writing an unchanged value would still fire @Published → re-render → KVO
        // write → … an endless loop at 100% CPU, so only forward real changes.
        MenuBarExtra(isInserted: Binding(
            get: { settings.showMenuBarIcon },
            set: { newValue in
                if newValue != AppSettings.shared.showMenuBarIcon { AppSettings.shared.showMenuBarIcon = newValue }
            }
        )) {
            MenuBarMenu()
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.menu)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppModel.shared.start()
        if CommandLine.arguments.contains("--settings") {
            SettingsWindowController.shared.show(section: CommandLine.arguments.contains("--appearance") ? .appearance : nil)
        }
    }

    /// Launching SnapAssist again (Finder, Spotlight, `open`) opens Settings — the way back
    /// in when the menu bar icon has been hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
