import AppKit
import SnapAssistCore
import SwiftUI

/// Click to record a global shortcut. Esc cancels, ⌫ clears.
struct ShortcutRecorderView: View {
    let combo: KeyCombo?
    let onChange: (KeyCombo?) -> Void

    @State private var recording = false
    @State private var monitor: Any?
    @State private var hint: String?

    var body: some View {
        HStack(spacing: 6) {
            Button(action: { recording ? stop() : start() }) {
                Text(label)
                    .font(.system(size: 12, weight: combo == nil || recording ? .regular : .medium, design: .rounded))
                    .foregroundStyle(recording ? Color.accentColor : (combo == nil ? .secondary : .primary))
                    .frame(minWidth: 110)
            }
            .buttonStyle(.bordered)
            .help(hint ?? "Click, then press the new shortcut. Esc cancels, Delete clears.")

            Button {
                onChange(nil)
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .opacity(combo != nil && !recording ? 1 : 0)
            .disabled(combo == nil || recording)
            .help("Remove shortcut")
        }
        .onDisappear { stop() }
    }

    private var label: String {
        if recording { return hint ?? "Type shortcut…" }
        return combo?.displayString ?? "Record Shortcut"
    }

    private func start() {
        recording = true
        hint = nil
        KeyboardShortcutManager.shared.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            switch Int(event.keyCode) {
            case 53:
                stop()
            case 51, 117:
                onChange(nil)
                stop()
            default:
                let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask).carbonModifiers
                let candidate = KeyCombo(keyCode: UInt32(event.keyCode), modifiers: mods)
                if candidate.isValidGlobalShortcut {
                    onChange(candidate)
                    stop()
                } else {
                    hint = "Add ⌘, ⌥ or ⌃"
                    NSSound.beep()
                }
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if monitor != nil || recording { KeyboardShortcutManager.shared.resume() }
        monitor = nil
        recording = false
        hint = nil
    }
}
