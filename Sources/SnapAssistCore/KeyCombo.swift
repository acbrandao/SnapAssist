import Foundation

/// A global keyboard shortcut: a virtual key code plus Carbon modifier flags
/// (the representation `RegisterEventHotKey` expects).
public struct KeyCombo: Codable, Hashable {
    public var keyCode: UInt32
    public var modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    // Carbon modifier masks (Events.h): cmdKey, shiftKey, optionKey, controlKey.
    public static let command: UInt32 = 1 << 8
    public static let shift: UInt32 = 1 << 9
    public static let option: UInt32 = 1 << 11
    public static let control: UInt32 = 1 << 12

    public var hasCommand: Bool { modifiers & Self.command != 0 }
    public var hasShift: Bool { modifiers & Self.shift != 0 }
    public var hasOption: Bool { modifiers & Self.option != 0 }
    public var hasControl: Bool { modifiers & Self.control != 0 }

    public var modifierSymbols: String {
        var s = ""
        if hasControl { s += "⌃" }
        if hasOption { s += "⌥" }
        if hasShift { s += "⇧" }
        if hasCommand { s += "⌘" }
        return s
    }

    public var keyName: String { KeyCodes.name(for: keyCode) }
    public var displayString: String { modifierSymbols + keyName }

    /// A global shortcut needs ⌘, ⌃ or ⌥ — unless it is a function key.
    public var isValidGlobalShortcut: Bool {
        hasCommand || hasControl || hasOption || KeyCodes.functionKeys.contains(keyCode)
    }
}

public enum KeyCodes {
    public static let a: UInt32 = 0, s: UInt32 = 1, d: UInt32 = 2, f: UInt32 = 3, h: UInt32 = 4, g: UInt32 = 5
    public static let z: UInt32 = 6, x: UInt32 = 7, c: UInt32 = 8, v: UInt32 = 9, b: UInt32 = 11, q: UInt32 = 12
    public static let w: UInt32 = 13, e: UInt32 = 14, r: UInt32 = 15, y: UInt32 = 16, t: UInt32 = 17
    public static let one: UInt32 = 18, two: UInt32 = 19, three: UInt32 = 20, four: UInt32 = 21
    public static let six: UInt32 = 22, five: UInt32 = 23, nine: UInt32 = 25, seven: UInt32 = 26
    public static let eight: UInt32 = 28, zero: UInt32 = 29
    public static let returnKey: UInt32 = 36, tab: UInt32 = 48, space: UInt32 = 49, delete: UInt32 = 51
    public static let escape: UInt32 = 53
    public static let leftArrow: UInt32 = 123, rightArrow: UInt32 = 124, downArrow: UInt32 = 125, upArrow: UInt32 = 126

    public static let functionKeys: Set<UInt32> = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106]

    private static let names: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
        12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4",
        22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O",
        32: "U", 33: "[", 34: "I", 35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
        42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space", 50: "`",
        51: "⌫", 53: "⎋", 65: "Num .", 67: "Num *", 69: "Num +", 75: "Num /", 76: "Num ↩", 78: "Num -",
        81: "Num =", 82: "Num 0", 83: "Num 1", 84: "Num 2", 85: "Num 3", 86: "Num 4", 87: "Num 5",
        88: "Num 6", 89: "Num 7", 91: "Num 8", 92: "Num 9",
        96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11", 105: "F13",
        106: "F16", 107: "F14", 109: "F10", 111: "F12", 113: "F15", 115: "↖", 116: "⇞", 117: "⌦",
        118: "F4", 119: "↘", 120: "F2", 121: "⇟", 122: "F1",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]

    public static func name(for keyCode: UInt32) -> String {
        names[keyCode] ?? "Key \(keyCode)"
    }
}

public enum DefaultShortcuts {
    private static let optCmd = KeyCombo.option | KeyCombo.command
    private static let ctrlOptCmd = KeyCombo.control | KeyCombo.option | KeyCombo.command

    /// Defaults from the product specification, plus a few extras.
    public static let bindings: [SnapAction: KeyCombo] = [
        .maximize: KeyCombo(keyCode: KeyCodes.upArrow, modifiers: optCmd),
        .restore: KeyCombo(keyCode: KeyCodes.downArrow, modifiers: optCmd),
        .leftHalf: KeyCombo(keyCode: KeyCodes.leftArrow, modifiers: optCmd),
        .rightHalf: KeyCombo(keyCode: KeyCodes.rightArrow, modifiers: optCmd),
        .topLeft: KeyCombo(keyCode: KeyCodes.one, modifiers: optCmd),
        .topRight: KeyCombo(keyCode: KeyCodes.two, modifiers: optCmd),
        .bottomLeft: KeyCombo(keyCode: KeyCodes.three, modifiers: optCmd),
        .bottomRight: KeyCombo(keyCode: KeyCodes.four, modifiers: optCmd),
        .center: KeyCombo(keyCode: KeyCodes.five, modifiers: optCmd),
        .leftThird: KeyCombo(keyCode: KeyCodes.six, modifiers: optCmd),
        .centerThird: KeyCombo(keyCode: KeyCodes.seven, modifiers: optCmd),
        .rightThird: KeyCombo(keyCode: KeyCodes.eight, modifiers: optCmd),
        .topHalf: KeyCombo(keyCode: KeyCodes.upArrow, modifiers: ctrlOptCmd),
        .bottomHalf: KeyCombo(keyCode: KeyCodes.downArrow, modifiers: ctrlOptCmd),
        .previousDisplay: KeyCombo(keyCode: KeyCodes.leftArrow, modifiers: ctrlOptCmd),
        .nextDisplay: KeyCombo(keyCode: KeyCodes.rightArrow, modifiers: ctrlOptCmd),
        .showLayoutSelector: KeyCombo(keyCode: KeyCodes.z, modifiers: optCmd),
        .tileWindows: KeyCombo(keyCode: KeyCodes.t, modifiers: ctrlOptCmd),
    ]
}

public enum ShortcutConflicts {
    /// Shortcuts macOS itself reserves (or that users rely on everywhere).
    public static let system: [KeyCombo: String] = [
        KeyCombo(keyCode: KeyCodes.space, modifiers: KeyCombo.command): "Spotlight",
        KeyCombo(keyCode: KeyCodes.tab, modifiers: KeyCombo.command): "App Switcher",
        KeyCombo(keyCode: KeyCodes.upArrow, modifiers: KeyCombo.control): "Mission Control",
        KeyCombo(keyCode: KeyCodes.downArrow, modifiers: KeyCombo.control): "App Exposé",
        KeyCombo(keyCode: KeyCodes.leftArrow, modifiers: KeyCombo.control): "Move Left a Space",
        KeyCombo(keyCode: KeyCodes.rightArrow, modifiers: KeyCombo.control): "Move Right a Space",
        KeyCombo(keyCode: KeyCodes.three, modifiers: KeyCombo.command | KeyCombo.shift): "Screenshot",
        KeyCombo(keyCode: KeyCodes.four, modifiers: KeyCombo.command | KeyCombo.shift): "Screenshot Selection",
        KeyCombo(keyCode: KeyCodes.five, modifiers: KeyCombo.command | KeyCombo.shift): "Screenshot Toolbar",
        KeyCombo(keyCode: KeyCodes.q, modifiers: KeyCombo.command): "Quit App",
        KeyCombo(keyCode: KeyCodes.w, modifiers: KeyCombo.command): "Close Window",
        KeyCombo(keyCode: KeyCodes.h, modifiers: KeyCombo.command): "Hide App",
        KeyCombo(keyCode: 46, modifiers: KeyCombo.command): "Minimize Window",
        KeyCombo(keyCode: KeyCodes.q, modifiers: KeyCombo.command | KeyCombo.control): "Lock Screen",
        KeyCombo(keyCode: KeyCodes.escape, modifiers: KeyCombo.command | KeyCombo.option): "Force Quit",
        KeyCombo(keyCode: KeyCodes.f, modifiers: KeyCombo.command | KeyCombo.control): "Enter Full Screen",
        KeyCombo(keyCode: KeyCodes.space, modifiers: KeyCombo.command | KeyCombo.control): "Emoji & Symbols",
    ]

    /// Combos that are popular inside common apps (still allowed, but worth a warning).
    public static let commonApps: [KeyCombo: String] = [
        KeyCombo(keyCode: KeyCodes.leftArrow, modifiers: KeyCombo.option | KeyCombo.command): "Previous tab in Safari, Chrome & Xcode",
        KeyCombo(keyCode: KeyCodes.rightArrow, modifiers: KeyCombo.option | KeyCombo.command): "Next tab in Safari, Chrome & Xcode",
        KeyCombo(keyCode: KeyCodes.one, modifiers: KeyCombo.option | KeyCombo.command): "Finder/IDE sidebar shortcuts in some apps",
    ]

    /// Maps each action to the other actions sharing its shortcut.
    public static func duplicates(in bindings: [SnapAction: KeyCombo]) -> [SnapAction: [SnapAction]] {
        var byCombo: [KeyCombo: [SnapAction]] = [:]
        for (action, combo) in bindings { byCombo[combo, default: []].append(action) }
        var result: [SnapAction: [SnapAction]] = [:]
        for actions in byCombo.values where actions.count > 1 {
            for a in actions { result[a] = actions.filter { $0 != a }.sorted { $0.rawValue < $1.rawValue } }
        }
        return result
    }

    public enum Issue: Hashable {
        case duplicate([SnapAction])
        case system(String)
        case app(String)
    }

    public static func issues(for action: SnapAction, in bindings: [SnapAction: KeyCombo]) -> [Issue] {
        guard let combo = bindings[action] else { return [] }
        var result: [Issue] = []
        if let dups = duplicates(in: bindings)[action] { result.append(.duplicate(dups)) }
        if let name = system[combo] { result.append(.system(name)) }
        if let name = commonApps[combo] { result.append(.app(name)) }
        return result
    }
}
