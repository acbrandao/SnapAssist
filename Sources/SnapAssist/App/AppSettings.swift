import AppKit
import SnapAssistCore
import SwiftUI

enum AnimationSpeed: String, CaseIterable, Identifiable {
    case off, fast, normal, slow
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var duration: Double {
        switch self {
        case .off: return 0
        case .fast: return 0.12
        case .normal: return 0.2
        case .slow: return 0.32
        }
    }
}

enum TargetDisplayMode: String, CaseIterable, Identifiable {
    case windowDisplay, cursorDisplay
    var id: String { rawValue }
    var title: String { self == .windowDisplay ? "Display containing the window" : "Display under the mouse pointer" }
}

enum SelectorPlacement: String, CaseIterable, Identifiable {
    case nearWindow, screenCenter, nearCursor, topOfScreen
    var id: String { rawValue }
    var title: String {
        switch self {
        case .nearWindow: return "Near the active window"
        case .screenCenter: return "Center of the screen"
        case .nearCursor: return "Near the mouse pointer"
        case .topOfScreen: return "Top of the screen"
        }
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { self == .system ? "Follow macOS" : rawValue.capitalized }
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum MenuBarIconStyle: String, CaseIterable, Identifiable {
    case colored, monochrome
    var id: String { rawValue }
    var title: String { self == .colored ? "Colored status dot" : "Monochrome" }
}

enum PreviewStyle: String, CaseIterable, Identifiable {
    case frosted, filled, outline
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum AccentChoice: String, CaseIterable, Identifiable {
    case system, blue, purple, pink, red, orange, yellow, green, graphite
    var id: String { rawValue }
    var title: String { self == .system ? "System" : rawValue.capitalized }
    var nsColor: NSColor {
        switch self {
        case .system: return .controlAccentColor
        case .blue: return .systemBlue
        case .purple: return .systemPurple
        case .pink: return .systemPink
        case .red: return .systemRed
        case .orange: return .systemOrange
        case .yellow: return .systemYellow
        case .green: return .systemGreen
        case .graphite: return .systemGray
        }
    }
    var color: Color { Color(nsColor: nsColor) }
}

enum SnapSound: String, CaseIterable, Identifiable {
    case tink = "Tink", pop = "Pop", morse = "Morse", purr = "Purr", bottle = "Bottle", frog = "Frog"
    var id: String { rawValue }
    func play() { NSSound(named: NSSound.Name(rawValue))?.play() }
}

/// All user preferences, persisted to UserDefaults on every change.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private static let d = UserDefaults.standard
    private static func value<T>(_ key: String, _ fallback: T) -> T { d.object(forKey: key) as? T ?? fallback }
    private static func choice<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
        d.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
    }
    private static func json<T: Decodable>(_ key: String, _ fallback: T) -> T {
        guard let data = d.data(forKey: key), let v = try? JSONDecoder().decode(T.self, from: data) else { return fallback }
        return v
    }
    private static func saveJSON<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { d.set(data, forKey: key) }
    }

    // General
    @Published var isEnabled: Bool = AppSettings.value("isEnabled", true) { didSet { Self.d.set(isEnabled, forKey: "isEnabled") } }
    @Published var showMenuBarIcon: Bool = AppSettings.value("showMenuBarIcon", true) { didSet { Self.d.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    @Published var startupNotification: Bool = AppSettings.value("startupNotification", false) { didSet { Self.d.set(startupNotification, forKey: "startupNotification") } }
    @Published var snapAssistFill: Bool = AppSettings.value("snapAssistFill", true) { didSet { Self.d.set(snapAssistFill, forKey: "snapAssistFill") } }
    @Published var showFeedbackHUD: Bool = AppSettings.value("showFeedbackHUD", true) { didSet { Self.d.set(showFeedbackHUD, forKey: "showFeedbackHUD") } }
    @Published var excludedBundleIDs: [String] = AppSettings.value("excludedBundleIDs", []) { didSet { Self.d.set(excludedBundleIDs, forKey: "excludedBundleIDs") } }
    @Published var hasCompletedOnboarding: Bool = AppSettings.value("hasCompletedOnboarding", false) { didSet { Self.d.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") } }

    // Keyboard
    @Published private var shortcutStore: [String: KeyCombo] = AppSettings.json("shortcuts", AppSettings.defaultShortcutStore) {
        didSet { Self.saveJSON(shortcutStore, "shortcuts") }
    }

    // Layouts
    @Published var windowGap: Double = AppSettings.value("windowGap", 0) { didSet { Self.d.set(windowGap, forKey: "windowGap") } }
    @Published var screenMargin: Double = AppSettings.value("screenMargin", 0) { didSet { Self.d.set(screenMargin, forKey: "screenMargin") } }
    @Published var tileThreeStyle: ThreeWindowTiling = AppSettings.choice("tileThreeStyle", .columns) { didSet { Self.d.set(tileThreeStyle.rawValue, forKey: "tileThreeStyle") } }
    @Published var selectorPlacement: SelectorPlacement = AppSettings.choice("selectorPlacement", .nearWindow) { didSet { Self.d.set(selectorPlacement.rawValue, forKey: "selectorPlacement") } }

    // Mouse
    @Published var dragSnapEnabled: Bool = AppSettings.value("dragSnapEnabled", true) { didSet { Self.d.set(dragSnapEnabled, forKey: "dragSnapEnabled") } }
    @Published var edgeThreshold: Double = AppSettings.value("edgeThreshold", 6) { didSet { Self.d.set(edgeThreshold, forKey: "edgeThreshold") } }
    @Published var cornerSize: Double = AppSettings.value("cornerSize", 80) { didSet { Self.d.set(cornerSize, forKey: "cornerSize") } }
    @Published var activationDelayMs: Double = AppSettings.value("activationDelayMs", 120) { didSet { Self.d.set(activationDelayMs, forKey: "activationDelayMs") } }
    @Published var previewStyle: PreviewStyle = AppSettings.choice("previewStyle", .frosted) { didSet { Self.d.set(previewStyle.rawValue, forKey: "previewStyle") } }
    @Published var animationSpeed: AnimationSpeed = AppSettings.choice("animationSpeed", .off) { didSet { Self.d.set(animationSpeed.rawValue, forKey: "animationSpeed") } }
    @Published var snapSoundEnabled: Bool = AppSettings.value("snapSoundEnabled", false) { didSet { Self.d.set(snapSoundEnabled, forKey: "snapSoundEnabled") } }
    @Published var snapSound: SnapSound = AppSettings.choice("snapSound", .tink) { didSet { Self.d.set(snapSound.rawValue, forKey: "snapSound") } }

    // Displays
    @Published var targetDisplay: TargetDisplayMode = AppSettings.choice("targetDisplay", .windowDisplay) { didSet { Self.d.set(targetDisplay.rawValue, forKey: "targetDisplay") } }
    @Published var moveAcrossDisplays: Bool = AppSettings.value("moveAcrossDisplays", true) { didSet { Self.d.set(moveAcrossDisplays, forKey: "moveAcrossDisplays") } }
    @Published var respectDockAndMenuBar: Bool = AppSettings.value("respectDockAndMenuBar", true) { didSet { Self.d.set(respectDockAndMenuBar, forKey: "respectDockAndMenuBar") } }
    @Published var displayOverrides: [String: DisplayOverride] = AppSettings.json("displayOverrides", [:]) { didSet { Self.saveJSON(displayOverrides, "displayOverrides") } }

    // Appearance
    @Published var appearance: AppearanceMode = AppSettings.choice("appearance", .system) { didSet { Self.d.set(appearance.rawValue, forKey: "appearance") } }
    @Published var accent: AccentChoice = AppSettings.choice("accent", .system) { didSet { Self.d.set(accent.rawValue, forKey: "accent") } }
    @Published var menuBarIconStyle: MenuBarIconStyle = AppSettings.choice("menuBarIconStyle", .colored) { didSet { Self.d.set(menuBarIconStyle.rawValue, forKey: "menuBarIconStyle") } }

    private init() {
        migrateShortcuts()
    }

    /// Gives actions added in a later version their default shortcut, without touching
    /// anything the user already customised (or deliberately cleared).
    private func migrateShortcuts() {
        let seenKey = "shortcutActionsSeen"
        let hadStoredShortcuts = Self.d.data(forKey: "shortcuts") != nil
        var seen = Set(Self.d.stringArray(forKey: seenKey) ?? [])
        if Self.d.stringArray(forKey: seenKey) == nil, hadStoredShortcuts {
            // Installs from before this bookkeeping existed knew every action except these.
            seen = Set(SnapAction.allCases.map(\.rawValue)).subtracting([SnapAction.tileWindows.rawValue])
        }
        var store = shortcutStore
        let used = Set(store.values)
        for (action, combo) in DefaultShortcuts.bindings
        where !seen.contains(action.rawValue) && store[action.rawValue] == nil && !used.contains(combo) {
            store[action.rawValue] = combo
        }
        if store != shortcutStore { shortcutStore = store }
        Self.d.set(SnapAction.allCases.map(\.rawValue), forKey: seenKey)
    }

    // MARK: Shortcuts

    private static var defaultShortcutStore: [String: KeyCombo] {
        Dictionary(uniqueKeysWithValues: DefaultShortcuts.bindings.map { ($0.key.rawValue, $0.value) })
    }

    var shortcuts: [SnapAction: KeyCombo] {
        var result: [SnapAction: KeyCombo] = [:]
        for (key, combo) in shortcutStore { if let a = SnapAction(rawValue: key) { result[a] = combo } }
        return result
    }

    func shortcut(for action: SnapAction) -> KeyCombo? { shortcutStore[action.rawValue] }

    func setShortcut(_ combo: KeyCombo?, for action: SnapAction) {
        shortcutStore[action.rawValue] = combo
    }

    func restoreDefaultShortcuts() { shortcutStore = Self.defaultShortcutStore }

    // MARK: Spacing

    func spacing(for display: Display) -> (gap: Double, margins: Insets) {
        if let o = displayOverrides[display.name], o.enabled {
            return (o.gap, Insets(all: o.margin))
        }
        return (windowGap, Insets(all: screenMargin))
    }

    var animationDuration: Double { animationSpeed.duration }
}
