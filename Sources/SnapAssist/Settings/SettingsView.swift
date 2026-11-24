import AppKit
import SnapAssistCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var accessibility = AccessibilityManager.shared

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $navigation.selection) { section in
                Label {
                    Text(section.title)
                } icon: {
                    Image(systemName: section.symbol)
                }
                .badge(section == .permissions && !accessibility.isTrusted ? Text("!") : nil)
                .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200, max: 240)
        } detail: {
            Group {
                switch navigation.selection ?? .general {
                case .general: GeneralSettingsView()
                case .shortcuts: ShortcutsSettingsView()
                case .layouts: LayoutsSettingsView()
                case .groups: GroupsSettingsView()
                case .mouse: MouseSettingsView()
                case .displays: DisplaysSettingsView()
                case .appearance: AppearanceSettingsView()
                case .permissions: PermissionsSettingsView()
                case .about: AboutSettingsView()
                }
            }
            .formStyle(.grouped)
            .navigationTitle((navigation.selection ?? .general).title)
        }
        .tint(settings.accent.color)
    }
}

// MARK: - General

struct GeneralSettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var model = AppModel.shared
    @ObservedObject var accessibility = AccessibilityManager.shared

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(nsImage: MenuBarIconRenderer.image(for: model.iconState, style: .colored))
                        .scaleEffect(1.6).frame(width: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusTitle).font(.headline)
                        Text(statusDetail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.isEnabled).toggleStyle(.switch).labelsHidden()
                }
                .padding(.vertical, 4)
            }

            Section("Startup") {
                Toggle("Launch SnapAssist at login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                if model.launchAtLoginNeedsApproval {
                    Text("Waiting for approval in System Settings › General › Login Items.")
                        .font(.caption).foregroundStyle(.orange)
                }
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarIcon)
                if !settings.showMenuBarIcon {
                    Text("With the icon hidden, open SnapAssist again from Finder or Spotlight to return to Settings.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Show a notification when SnapAssist starts", isOn: $settings.startupNotification)
            }

            Section("Snapping Behavior") {
                Toggle("Offer other windows for the remaining areas (Snap Assist)", isOn: $settings.snapAssistFill)
                Toggle("Pressing ←/→ again moves the window to the next display", isOn: $settings.moveAcrossDisplays)
                Toggle("Show on-screen messages when a window can't be snapped", isOn: $settings.showFeedbackHUD)
                Picker("Window animation", selection: $settings.animationSpeed) {
                    ForEach(AnimationSpeed.allCases) { Text($0.title).tag($0) }
                }
            }

            ExcludedAppsSection()
        }
    }

    private var statusTitle: String {
        if !accessibility.isTrusted { return "Permission Required" }
        return settings.isEnabled ? "SnapAssist is On" : "SnapAssist is Off"
    }

    private var statusDetail: String {
        if !accessibility.isTrusted { return "Grant Accessibility access in the Permissions section to move windows." }
        return settings.isEnabled ? "Shortcuts, Snap Layouts and drag-to-snap are active." : "Window snapping is paused."
    }
}

struct ExcludedAppsSection: View {
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        Section {
            if settings.excludedBundleIDs.isEmpty {
                Text("No excluded apps").foregroundStyle(.secondary)
            }
            ForEach(settings.excludedBundleIDs, id: \.self) { id in
                HStack {
                    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 18, height: 18)
                        Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
                    } else {
                        Text(id)
                    }
                    Spacer()
                    Button(role: .destructive) {
                        settings.excludedBundleIDs.removeAll { $0 == id }
                    } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless)
                }
            }
            Menu("Add Running App…") {
                ForEach(runningApps, id: \.bundleIdentifier) { app in
                    Button(app.localizedName ?? app.bundleIdentifier ?? "App") {
                        if let id = app.bundleIdentifier { settings.excludedBundleIDs.append(id) }
                    }
                }
            }
            .fixedSize()
        } header: {
            Text("Excluded Apps")
        } footer: {
            Text("SnapAssist never moves windows of these apps.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .filter { !settings.excludedBundleIDs.contains($0.bundleIdentifier!) }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }
}

// MARK: - Keyboard Shortcuts

struct ShortcutsSettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var shortcuts = KeyboardShortcutManager.shared

    var body: some View {
        Form {
            ForEach(SnapAction.Category.allCases, id: \.self) { category in
                Section(category.rawValue) {
                    ForEach(SnapAction.allCases.filter { $0.category == category }) { action in
                        row(action)
                    }
                }
            }
            Section {
                HStack {
                    Text("Shortcuts work in every app while SnapAssist is running. When SnapAssist is turned off, only the Enable / Disable shortcut stays active.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults") { settings.restoreDefaultShortcuts() }
                }
            }
        }
    }

    private func row(_ action: SnapAction) -> some View {
        let issues = ShortcutConflicts.issues(for: action, in: settings.shortcuts)
        let failure = shortcuts.registrationFailures[action]
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(action.title, systemImage: action.symbolName)
                Spacer()
                ShortcutRecorderView(combo: settings.shortcut(for: action)) { settings.setShortcut($0, for: action) }
            }
            ForEach(issues, id: \.self) { issue in
                switch issue {
                case let .duplicate(others):
                    warning("Also assigned to \(others.map(\.title).joined(separator: ", "))", color: .red)
                case let .system(name):
                    warning("Conflicts with the macOS shortcut for \(name)", color: .orange)
                case let .app(name):
                    warning("Overrides: \(name)", color: .secondary)
                }
            }
            if let failure, settings.isEnabled { warning(failure, color: .red) }
        }
    }

    private func warning(_ text: String, color: Color) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.caption)
            .foregroundStyle(color)
            .padding(.leading, 28)
    }
}

// MARK: - Snap Layouts

struct LayoutsSettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var manager = SnapLayoutManager.shared

    @State private var newName = ""
    @State private var columns = 2
    @State private var rows = 2
    @State private var spanFirst = false

    var body: some View {
        Form {
            Section("Spacing") {
                LabeledSlider(title: "Space between windows", value: $settings.windowGap, range: 0...40, unit: "pt")
                LabeledSlider(title: "Screen margins", value: $settings.screenMargin, range: 0...60, unit: "pt")
                Picker("Show Snap Layouts", selection: $settings.selectorPlacement) {
                    ForEach(SelectorPlacement.allCases) { Text($0.title).tag($0) }
                }
            }

            Section {
                Picker("With three windows", selection: $settings.tileThreeStyle) {
                    ForEach(ThreeWindowTiling.allCases) { Text($0.title).tag($0) }
                }
                HStack(spacing: 14) {
                    ForEach([2, 3, 4, 6], id: \.self) { n in
                        VStack(spacing: 4) {
                            LayoutThumbnail(regions: TileLayout.regions(count: n, threeWindowStyle: settings.tileThreeStyle),
                                            accent: settings.accent.color, spacing: 2, cornerRadius: 2)
                                .frame(width: 64, height: 40)
                            Text("\(n) windows").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 2)
            } header: {
                Text("Tile Windows")
            } footer: {
                Text("“Tile Windows” (\(settings.shortcut(for: .tileWindows)?.displayString ?? "no shortcut")) arranges every visible window on the current display, frontmost window first: 2 → side by side, 3 → your choice above, 4 → quadrants, 5 or more → an even grid.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Layouts") {
                ForEach($manager.layouts) { $layout in
                    LayoutRow(layout: $layout)
                }
            }

            Section("Create a Custom Layout") {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Name", text: $newName, prompt: Text("My Layout"))
                        Stepper("Columns: \(columns)", value: $columns, in: 1...5)
                        Stepper("Rows: \(rows)", value: $rows, in: 1...4)
                        Toggle("First column spans all rows", isOn: $spanFirst).disabled(columns < 2)
                    }
                    VStack(spacing: 8) {
                        LayoutThumbnail(regions: draftRegions, accent: settings.accent.color)
                            .frame(width: 150, height: 94)
                        Button("Add Layout") {
                            manager.addCustom(name: newName, regions: draftRegions)
                            newName = ""
                        }
                        .disabled(draftRegions.count < 2)
                    }
                }
                Text("After adding, expand a custom layout to fine-tune each region's position and size.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var draftRegions: [UnitRect] {
        SnapLayout.gridRegions(columns: columns, rows: rows, spanFirstColumn: spanFirst && columns > 1)
    }
}

struct LayoutRow: View {
    @Binding var layout: SnapLayout
    @ObservedObject var settings = AppSettings.shared
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                LayoutThumbnail(regions: layout.regions, accent: settings.accent.color, spacing: 2, cornerRadius: 2)
                    .frame(width: 64, height: 40)
                    .opacity(layout.isEnabled ? 1 : 0.4)
                if layout.isBuiltIn {
                    Text(layout.name)
                } else {
                    TextField("Name", text: $layout.name).textFieldStyle(.plain)
                }
                Spacer()
                if layout.supportsRatio || !layout.isBuiltIn {
                    Button {
                        withAnimation { expanded.toggle() }
                    } label: { Image(systemName: expanded ? "chevron.up" : "slider.horizontal.3") }
                    .buttonStyle(.borderless)
                    .help("Customize proportions")
                }
                if !layout.isBuiltIn {
                    Button(role: .destructive) { SnapLayoutManager.shared.delete(layout) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                }
                Toggle("", isOn: $layout.isEnabled).labelsHidden().toggleStyle(.switch).controlSize(.small)
            }
            if expanded {
                if layout.supportsRatio {
                    HStack {
                        Text("Split")
                        Slider(value: $layout.ratio, in: 0.2...0.8, step: 0.05)
                        Text("\(Int((layout.ratio * 100).rounded())) / \(Int(((1 - layout.ratio) * 100).rounded()))")
                            .monospacedDigit().frame(width: 60, alignment: .trailing)
                        if layout.isBuiltIn {
                            Button("Reset") { SnapLayoutManager.shared.resetBuiltIn(layout) }.controlSize(.small)
                        }
                    }
                    .padding(.leading, 76)
                }
                if layout.kind == .custom {
                    CustomRegionsEditor(regions: $layout.customRegions).padding(.leading, 76)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct CustomRegionsEditor: View {
    @Binding var regions: [UnitRect]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("#").frame(width: 18)
                ForEach(["X %", "Y %", "Width %", "Height %"], id: \.self) { Text($0).frame(width: 64) }
            }
            .font(.caption).foregroundStyle(.secondary)
            ForEach(regions.indices, id: \.self) { i in
                HStack {
                    Text("\(i + 1)").frame(width: 18).foregroundStyle(.secondary)
                    percentField($regions[i].x)
                    percentField($regions[i].y)
                    percentField($regions[i].width)
                    percentField($regions[i].height)
                    Button { regions.remove(at: i) } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless)
                        .disabled(regions.count <= 1)
                }
            }
            Button("Add Region") { regions.append(UnitRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)) }
                .controlSize(.small)
            if regions.contains(where: { !$0.isValid }) {
                Label("Regions must stay within 0–100% of the screen; invalid regions are ignored.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
    }

    private func percentField(_ value: Binding<Double>) -> some View {
        TextField("", value: Binding(get: { (value.wrappedValue * 100).rounded() }, set: { value.wrappedValue = $0 / 100 }),
                  format: .number)
            .frame(width: 64)
            .multilineTextAlignment(.trailing)
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var unit: String = ""

    var body: some View {
        HStack {
            Text(title)
            Slider(value: $value, in: range, step: step)
            Text("\(Int(value.rounded())) \(unit)").monospacedDigit().frame(width: 64, alignment: .trailing).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Snap Groups

struct GroupsSettingsView: View {
    @ObservedObject var manager = SnapGroupManager.shared
    @ObservedObject var accessibility = AccessibilityManager.shared
    @State private var newName = ""

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Group name", text: $newName, prompt: Text("e.g. Coding"))
                    Button("Save Current Windows") {
                        manager.captureCurrentArrangement(named: newName)
                        newName = ""
                    }
                    .disabled(!accessibility.isTrusted)
                }
            } header: {
                Text("New Group")
            } footer: {
                Text("Arrange your windows (with shortcuts or Snap Layouts), then save them. Every visible window on the current Space is captured; remove the ones you don't need below.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            if manager.groups.isEmpty {
                Section { Text("No saved groups yet.").foregroundStyle(.secondary) }
            }

            ForEach($manager.groups) { $group in
                Section {
                    HStack {
                        TextField("Name", text: $group.name).font(.headline)
                        Spacer()
                        Button("Restore") { manager.restore(group) }.disabled(!accessibility.isTrusted)
                        Button(role: .destructive) { manager.delete(group) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                    }
                    GroupPreview(group: group).frame(height: 70)
                    ForEach(group.members) { member in
                        HStack {
                            appIcon(member.bundleID)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(member.appName)
                                if let title = member.windowTitle {
                                    Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer()
                            Text(describe(member.unitRect)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                            Button { manager.removeMember(member, from: group) } label: { Image(systemName: "minus.circle") }
                                .buttonStyle(.borderless)
                                .help("Remove from group")
                        }
                    }
                    Toggle("Restore automatically when these apps are opened", isOn: $group.autoRestore)
                    Toggle("Open apps that aren't running when restoring", isOn: $group.launchMissingApps)
                }
            }
        }
    }

    private func appIcon(_ bundleID: String) -> some View {
        Group {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
            } else {
                Image(systemName: "app.dashed").resizable()
            }
        }
        .frame(width: 20, height: 20)
    }

    private func describe(_ u: UnitRect) -> String {
        "\(Int(u.x * 100)),\(Int(u.y * 100)) · \(Int(u.width * 100))×\(Int(u.height * 100))%"
    }
}

/// Miniature of a group's arrangement (members overlaid on one screen outline).
struct GroupPreview: View {
    let group: SnapGroup
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        HStack {
            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.06))
                LayoutThumbnail(regions: group.members.map(\.unitRect), filled: Set(group.members.indices),
                                accent: settings.accent.color, spacing: 2, cornerRadius: 2)
            }
            .aspectRatio(16 / 10, contentMode: .fit)
            Spacer()
        }
    }
}

// MARK: - Mouse

struct MouseSettingsView: View {
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        Form {
            Section {
                Toggle("Snap windows by dragging them to screen edges", isOn: $settings.dragSnapEnabled)
            } footer: {
                Text("Drag a window by its title bar to the left or right edge for halves, to the top for maximize, or into a corner for quadrants. Release to snap. Keyboard shortcuts keep working when this is off.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Sensitivity") {
                LabeledSlider(title: "Edge activation distance", value: $settings.edgeThreshold, range: 1...40, unit: "pt")
                LabeledSlider(title: "Corner size", value: $settings.cornerSize, range: 20...240, step: 5, unit: "pt")
                LabeledSlider(title: "Delay before preview", value: $settings.activationDelayMs, range: 0...600, step: 10, unit: "ms")
            }
            .disabled(!settings.dragSnapEnabled)

            Section("Preview & Feedback") {
                Picker("Preview style", selection: $settings.previewStyle) {
                    ForEach(PreviewStyle.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Snap animation", selection: $settings.animationSpeed) {
                    ForEach(AnimationSpeed.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Play a sound when a window snaps", isOn: $settings.snapSoundEnabled)
                if settings.snapSoundEnabled {
                    Picker("Sound", selection: $settings.snapSound) {
                        ForEach(SnapSound.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .onChange(of: settings.snapSound) { _, sound in sound.play() }
                }
            }
            .disabled(!settings.dragSnapEnabled)

            if ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 15 {
                Section {
                    Label("macOS 15 and later include their own edge tiling. Turn off System Settings › Desktop & Dock › “Drag windows to screen edges to tile” to avoid two previews.",
                          systemImage: "info.circle")
                        .font(.caption)
                }
            }
        }
    }
}

// MARK: - Displays

struct DisplaysSettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @State private var displays = DisplayManager.shared.displays

    var body: some View {
        Form {
            Section("Behavior") {
                Picker("Snap shortcuts act on", selection: $settings.targetDisplay) {
                    ForEach(TargetDisplayMode.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Pressing ←/→ at a screen edge moves the window to the adjacent display", isOn: $settings.moveAcrossDisplays)
                Toggle("Respect the Dock and menu bar", isOn: $settings.respectDockAndMenuBar)
            }

            Section {
                ForEach(displays, id: \.id) { display in
                    DisplayRow(display: display)
                }
            } header: {
                Text("Connected Displays")
            } footer: {
                Text("Give a display its own spacing, e.g. larger gaps on an external monitor.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displays = DisplayManager.shared.displays
        }
    }
}

struct DisplayRow: View {
    let display: Display
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        let binding = Binding<DisplayOverride>(
            get: { settings.displayOverrides[display.name] ?? DisplayOverride(gap: settings.windowGap, margin: settings.screenMargin) },
            set: { settings.displayOverrides[display.name] = $0 }
        )
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: display.isMain ? "display" : "display.2").foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(display.name + (display.isMain ? "  (Main)" : ""))
                    Text("\(Int(display.frame.width)) × \(Int(display.frame.height)) pt · @\(Int(display.scale))x · origin \(Int(display.frame.minX)), \(Int(display.frame.minY))")
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Toggle("Custom spacing", isOn: binding.enabled).toggleStyle(.switch).controlSize(.small)
            }
            if binding.wrappedValue.enabled {
                LabeledSlider(title: "Gap", value: binding.gap, range: 0...40, unit: "pt").padding(.leading, 28)
                LabeledSlider(title: "Margin", value: binding.margin, range: 0...60, unit: "pt").padding(.leading, 28)
            }
        }
    }
}

// MARK: - Appearance

struct AppearanceSettingsView: View {
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        Form {
            Section("Theme") {
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    Text("Accent color")
                    Spacer()
                    ForEach(AccentChoice.allCases) { choice in
                        Button { settings.accent = choice } label: {
                            Circle()
                                .fill(choice == .system
                                      ? AnyShapeStyle(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .red], center: .center))
                                      : AnyShapeStyle(choice.color))
                                .frame(width: 18, height: 18)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(settings.accent == choice ? 0.8 : 0), lineWidth: 2).padding(-3))
                        }
                        .buttonStyle(.plain)
                        .help(choice.title)
                    }
                }
            }

            Section("Animation") {
                Picker("Window animation", selection: $settings.animationSpeed) {
                    ForEach(AnimationSpeed.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Animation moves the window in small steps through Accessibility. “Off” is the fastest and most reliable with heavy apps.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Menu Bar Icon") {
                Picker("Style", selection: $settings.menuBarIconStyle) {
                    ForEach(MenuBarIconStyle.allCases) { Text($0.title).tag($0) }
                }
                HStack(spacing: 28) {
                    iconPreview(.active, "On")
                    iconPreview(.disabled, "Off")
                    iconPreview(.permissionRequired, "Needs permission")
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func iconPreview(_ state: MenuBarIconState, _ title: String) -> some View {
        VStack(spacing: 6) {
            Image(nsImage: MenuBarIconRenderer.image(for: state, style: settings.menuBarIconStyle))
                .scaleEffect(1.5)
                .frame(width: 44, height: 30)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)))
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Permissions

struct PermissionsSettingsView: View {
    @ObservedObject var accessibility = AccessibilityManager.shared

    var body: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: accessibility.isTrusted ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(accessibility.isTrusted ? .green : .orange)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Accessibility").font(.headline)
                        Text(accessibility.isTrusted ? "Granted — SnapAssist can move and resize windows." : "Required — SnapAssist can't move windows yet.")
                            .foregroundStyle(accessibility.isTrusted ? Color.secondary : Color.orange)
                        Text("macOS only lets apps reposition other apps' windows through the Accessibility API. SnapAssist uses it to read the position of the window you're working with, move and resize it, and to notice when you drag a window to a screen edge. It never reads window contents or keystrokes and makes no network connections.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !accessibility.isTrusted {
                    HStack {
                        Button("Request Access…") { accessibility.requestAccess() }.buttonStyle(.borderedProminent)
                        Button("Open System Settings") { accessibility.openSystemSettings() }
                        Spacer()
                        Button("Check Again") { accessibility.refresh() }
                    }
                }
            }

            if !accessibility.isTrusted {
                Section("How to grant access") {
                    step(1, "Click “Request Access…” (or “Open System Settings”).")
                    step(2, "In Privacy & Security › Accessibility, switch SnapAssist on. Click + and choose SnapAssist.app if it isn't listed.")
                    step(3, "Come back here — SnapAssist notices the change within a couple of seconds, no restart needed.")
                }
            }

            Section {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "rectangle.dashed.badge.record").font(.system(size: 22)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Screen Recording — Not required").font(.headline)
                        Text("SnapAssist identifies windows by app icon and title (via Accessibility), so it never needs to capture your screen.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            Section("Troubleshooting") {
                Text("If SnapAssist is switched on in System Settings but still shows a warning, the app was probably rebuilt or moved: remove it from the Accessibility list with the − button, then add it again.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.caption.bold()).frame(width: 20, height: 20).background(Circle().fill(Color.accentColor.opacity(0.2)))
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - About

struct AboutSettingsView: View {
    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SnapAssist").font(.title2.bold())
                        Text("Version \(version)").foregroundStyle(.secondary)
                        Text("Windows-style window snapping for macOS. Everything stays on this Mac: no accounts, no network access.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }
            Section("Data") {
                LabeledContent("Settings", value: "UserDefaults")
                LabeledContent("Layouts & groups") {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([PersistenceManager.shared.directory]) }
                }
            }
        }
    }

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        return "\(v) (\(b))"
    }
}
