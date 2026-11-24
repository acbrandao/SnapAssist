import AppKit
import Carbon
import SnapAssistCore

/// Global hotkeys via Carbon `RegisterEventHotKey`. This API needs no special permission,
/// is delivered only for the exact registered combos (no keystroke monitoring), and costs
/// nothing while idle.
final class KeyboardShortcutManager: ObservableObject {
    static let shared = KeyboardShortcutManager()

    /// Called on the main thread when a registered shortcut is pressed.
    var handler: ((SnapAction) -> Void)?

    /// Actions whose shortcut another app has already claimed.
    @Published private(set) var registrationFailures: [SnapAction: String] = [:]

    private var hotKeys: [UInt32: (ref: EventHotKeyRef, action: SnapAction)] = [:]
    private var eventHandler: EventHandlerRef?
    private var lastBindings: [SnapAction: KeyCombo] = [:]
    private var suspendCount = 0
    private let signature: OSType = 0x534E_4150 // 'SNAP'

    private init() {
        installHandler()
    }

    private func installHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            guard status == noErr else { return status }
            let manager = Unmanaged<KeyboardShortcutManager>.fromOpaque(userData).takeUnretainedValue()
            manager.fire(id: hotKeyID.id)
            return noErr
        }, 1, &spec, userData, &eventHandler)
    }

    private func fire(id: UInt32) {
        guard let action = hotKeys[id]?.action else { return }
        DispatchQueue.main.async { [weak self] in self?.handler?(action) }
    }

    /// Replaces all registrations with `bindings`.
    func register(_ bindings: [SnapAction: KeyCombo]) {
        lastBindings = bindings
        guard suspendCount == 0 else { return }
        unregisterAll()
        var failures: [SnapAction: String] = [:]
        var nextID: UInt32 = 1
        // Register in a stable order so a duplicate combo always resolves the same way.
        for action in SnapAction.allCases {
            guard let combo = bindings[action] else { continue }
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: signature, id: nextID)
            let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref {
                hotKeys[nextID] = (ref, action)
                nextID += 1
            } else {
                failures[action] = status == OSStatus(eventHotKeyExistsErr)
                    ? "Already in use by another app or by another SnapAssist action"
                    : "Could not be registered (error \(status))"
            }
        }
        registrationFailures = failures
    }

    func unregisterAll() {
        for (_, entry) in hotKeys { UnregisterEventHotKey(entry.ref) }
        hotKeys.removeAll()
    }

    /// Temporarily releases all hotkeys (while the user records a new shortcut).
    func suspend() {
        suspendCount += 1
        if suspendCount == 1 { unregisterAll() }
    }

    func resume() {
        suspendCount = max(0, suspendCount - 1)
        if suspendCount == 0 { register(lastBindings) }
    }
}

extension NSEvent.ModifierFlags {
    /// Converts Cocoa modifier flags to Carbon hotkey modifiers.
    var carbonModifiers: UInt32 {
        var m: UInt32 = 0
        if contains(.command) { m |= KeyCombo.command }
        if contains(.option) { m |= KeyCombo.option }
        if contains(.control) { m |= KeyCombo.control }
        if contains(.shift) { m |= KeyCombo.shift }
        return m
    }
}
