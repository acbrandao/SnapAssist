import AppKit
import SnapAssistCore
import SwiftUI

enum MenuBarIconState {
    case active, disabled, permissionRequired
}

/// Draws the menu bar glyph: a snap-layout grid (one tall pane + two stacked panes).
/// - Active: green status dot (colored style) or solid glyph (monochrome).
/// - Disabled: same glyph, muted.
/// - Permission required: amber warning badge.
enum MenuBarIconRenderer {
    static func image(for state: MenuBarIconState, style: MenuBarIconStyle) -> NSImage {
        let size = NSSize(width: 22, height: 16)
        let colored = style == .colored && state != .disabled
        let image = NSImage(size: size, flipped: false) { _ in
            let glyphAlpha: CGFloat = state == .disabled ? 0.4 : 1
            // Colored images can't be template images, so pick the glyph colour explicitly
            // for the menu bar's current appearance.
            let isDark = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let base: NSColor = colored ? (isDark ? .white : .black) : .black
            let ink = base.withAlphaComponent(glyphAlpha)

            let frame = NSRect(x: 2, y: 2, width: 16, height: 12)
            let outline = NSBezierPath(roundedRect: frame.insetBy(dx: 0.75, dy: 0.75), xRadius: 2.6, yRadius: 2.6)
            outline.lineWidth = 1.5
            ink.setStroke()
            outline.stroke()

            let inner = frame.insetBy(dx: 3, dy: 3)
            let split = inner.minX + inner.width * 0.5
            let paneFill = ink.withAlphaComponent(glyphAlpha * (state == .disabled && style == .monochrome ? 0.6 : 1))
            paneFill.setFill()
            NSBezierPath(roundedRect: NSRect(x: inner.minX, y: inner.minY, width: split - inner.minX - 0.75, height: inner.height),
                         xRadius: 0.8, yRadius: 0.8).fill()
            let rightX = split + 0.75
            let halfH = (inner.height - 1.5) / 2
            NSBezierPath(roundedRect: NSRect(x: rightX, y: inner.maxY - halfH, width: inner.maxX - rightX, height: halfH),
                         xRadius: 0.8, yRadius: 0.8).fill()
            NSBezierPath(roundedRect: NSRect(x: rightX, y: inner.minY, width: inner.maxX - rightX, height: halfH),
                         xRadius: 0.8, yRadius: 0.8).fill()

            switch state {
            case .active where style == .colored:
                drawBadge(center: NSPoint(x: 18, y: 3.5), radius: 3.2) {
                    NSColor.systemGreen.setFill()
                    NSBezierPath(ovalIn: NSRect(x: 14.8, y: 0.3, width: 6.4, height: 6.4)).fill()
                }
            case .permissionRequired:
                drawBadge(center: NSPoint(x: 18, y: 4), radius: 4.2) {
                    let tri = NSBezierPath()
                    tri.move(to: NSPoint(x: 18, y: 8.2))
                    tri.line(to: NSPoint(x: 22, y: 0.5))
                    tri.line(to: NSPoint(x: 14, y: 0.5))
                    tri.close()
                    (style == .colored ? NSColor.systemOrange : NSColor.black).setFill()
                    tri.fill()
                    if style == .colored {
                        NSColor.white.setFill()
                        NSBezierPath(rect: NSRect(x: 17.4, y: 3.4, width: 1.2, height: 3)).fill()
                        NSBezierPath(rect: NSRect(x: 17.4, y: 1.6, width: 1.2, height: 1.1)).fill()
                    }
                }
            case .disabled where style == .monochrome:
                // Diagonal slash through the glyph.
                drawBadge(center: .zero, radius: 0, knockout: false) {
                    let slash = NSBezierPath()
                    slash.move(to: NSPoint(x: 2, y: 15))
                    slash.line(to: NSPoint(x: 19, y: 1))
                    slash.lineWidth = 1.6
                    NSColor.black.setStroke()
                    slash.stroke()
                }
            default:
                break
            }
            return true
        }
        image.isTemplate = !colored
        image.accessibilityDescription = {
            switch state {
            case .active: return "SnapAssist: On"
            case .disabled: return "SnapAssist: Off"
            case .permissionRequired: return "SnapAssist: Accessibility permission required"
            }
        }()
        return image
    }

    /// Clears a ring around the badge so it reads clearly on top of the glyph.
    private static func drawBadge(center: NSPoint, radius: CGFloat, knockout: Bool = true, draw: () -> Void) {
        if knockout, let ctx = NSGraphicsContext.current {
            ctx.saveGraphicsState()
            ctx.compositingOperation = .clear
            let r = radius + 1.3
            NSBezierPath(ovalIn: NSRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)).fill()
            ctx.restoreGraphicsState()
        }
        draw()
    }
}

/// The status item label: re-renders whenever enabled/permission/style change.
struct MenuBarLabel: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var accessibility = AccessibilityManager.shared

    var body: some View {
        let state: MenuBarIconState = !accessibility.isTrusted ? .permissionRequired : (settings.isEnabled ? .active : .disabled)
        Image(nsImage: MenuBarIconRenderer.image(for: state, style: settings.menuBarIconStyle))
    }
}

/// The menu shown from the menu bar extra.
struct MenuBarMenu: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var accessibility = AccessibilityManager.shared
    @ObservedObject var layouts = SnapLayoutManager.shared
    @ObservedObject var groups = SnapGroupManager.shared
    @ObservedObject var model = AppModel.shared

    var body: some View {
        if !accessibility.isTrusted {
            Label("Accessibility Permission Required", systemImage: "exclamationmark.triangle.fill")
            Button("Why SnapAssist Needs Access…") { model.showPermissionHelp() }
            Button("Grant Access in System Settings…") {
                accessibility.requestAccess()
                model.showPermissionHelp()
            }
            Divider()
        }

        Text(settings.isEnabled ? "SnapAssist: ON" : "SnapAssist: OFF")
        Toggle("Enable Window Snapping", isOn: $settings.isEnabled)
            .keyboardShortcut(settings.shortcut(for: .toggleEnabled)?.swiftUIShortcut)

        Divider()

        Button("Open Snap Layouts…") { LayoutSelectorController.shared.show() }
            .keyboardShortcut(settings.shortcut(for: .showLayoutSelector)?.swiftUIShortcut)
            .disabled(!settings.isEnabled || !accessibility.isTrusted)
        Text("Current Layout: \(layouts.activeLayout?.name ?? "None")")

        Button("Tile Windows on This Display") { SnapEngine.shared.perform(.tileWindows) }
            .keyboardShortcut(settings.shortcut(for: .tileWindows)?.swiftUIShortcut)
            .disabled(!settings.isEnabled || !accessibility.isTrusted)

        Menu("Snap Active Window") {
            ForEach(SnapAction.Category.allCases.filter { $0 != .app && $0 != .arrange }, id: \.self) { category in
                Section(category.rawValue) {
                    ForEach(SnapAction.allCases.filter { $0.category == category }) { action in
                        Button { SnapEngine.shared.perform(action) } label: {
                            Label(action.title, systemImage: action.symbolName)
                        }
                        .keyboardShortcut(settings.shortcut(for: action)?.swiftUIShortcut)
                    }
                }
            }
        }
        .disabled(!settings.isEnabled || !accessibility.isTrusted)

        Menu("Snap Groups") {
            if groups.groups.isEmpty {
                Text("No saved groups")
            }
            ForEach(groups.groups) { group in
                Button("\(group.name)  (\(group.members.count))") { groups.restore(group) }
            }
            Divider()
            Button("Save Current Windows as Group…") { promptForGroupName() }
            Button("Manage Groups…") { SettingsWindowController.shared.show(section: .groups) }
        }
        .disabled(!accessibility.isTrusted)

        Divider()

        Button("Keyboard Shortcuts…") { SettingsWindowController.shared.show(section: .shortcuts) }
        Button("Settings…") { SettingsWindowController.shared.show() }
            .keyboardShortcut(",", modifiers: .command)
        Toggle("Launch at Login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))

        Divider()

        Button("Quit SnapAssist") { NSApp.terminate(nil) }
            .keyboardShortcut("q", modifiers: .command)
    }

    private func promptForGroupName() {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "Save Snap Group"
            alert.informativeText = "Saves the position of every visible window so the whole arrangement can be restored later."
            let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
            field.placeholderString = "Group name"
            field.stringValue = "Group \(SnapGroupManager.shared.groups.count + 1)"
            alert.accessoryView = field
            alert.addButton(withTitle: "Save")
            alert.addButton(withTitle: "Cancel")
            alert.window.initialFirstResponder = field
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn {
                SnapGroupManager.shared.captureCurrentArrangement(named: field.stringValue)
            }
        }
    }
}

extension KeyCombo {
    /// SwiftUI representation, used to display shortcuts next to menu items.
    var swiftUIShortcut: KeyboardShortcut? {
        let key: KeyEquivalent
        switch keyCode {
        case KeyCodes.upArrow: key = .upArrow
        case KeyCodes.downArrow: key = .downArrow
        case KeyCodes.leftArrow: key = .leftArrow
        case KeyCodes.rightArrow: key = .rightArrow
        case KeyCodes.returnKey: key = .return
        case KeyCodes.space: key = .space
        case KeyCodes.tab: key = .tab
        default:
            let name = keyName
            guard name.count == 1, let ch = name.lowercased().first else { return nil }
            key = KeyEquivalent(ch)
        }
        var mods: EventModifiers = []
        if hasCommand { mods.insert(.command) }
        if hasOption { mods.insert(.option) }
        if hasControl { mods.insert(.control) }
        if hasShift { mods.insert(.shift) }
        return KeyboardShortcut(key, modifiers: mods)
    }
}
