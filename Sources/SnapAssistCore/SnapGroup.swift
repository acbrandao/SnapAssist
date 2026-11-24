import Foundation

/// One application window inside a saved Snap Group.
public struct SnapGroupMember: Codable, Hashable, Identifiable {
    public var id: UUID
    public var bundleID: String
    public var appName: String
    public var windowTitle: String?
    public var unitRect: UnitRect
    public var displayID: UInt32?
    public var displayName: String?

    public init(id: UUID = UUID(), bundleID: String, appName: String, windowTitle: String?, unitRect: UnitRect,
                displayID: UInt32?, displayName: String?) {
        self.id = id
        self.bundleID = bundleID
        self.appName = appName
        self.windowTitle = windowTitle
        self.unitRect = unitRect
        self.displayID = displayID
        self.displayName = displayName
    }
}

/// A named arrangement of several application windows.
public struct SnapGroup: Codable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var members: [SnapGroupMember]
    public var autoRestore: Bool
    public var launchMissingApps: Bool
    public var createdAt: Date

    public init(id: UUID = UUID(), name: String, members: [SnapGroupMember], autoRestore: Bool = false,
                launchMissingApps: Bool = false, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.members = members
        self.autoRestore = autoRestore
        self.launchMissingApps = launchMissingApps
        self.createdAt = createdAt
    }
}

/// Per-display spacing overrides.
public struct DisplayOverride: Codable, Hashable {
    public var enabled: Bool
    public var gap: Double
    public var margin: Double

    public init(enabled: Bool = false, gap: Double = 0, margin: Double = 0) {
        self.enabled = enabled
        self.gap = gap
        self.margin = margin
    }
}
