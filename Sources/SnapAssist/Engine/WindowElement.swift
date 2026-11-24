import AppKit
import ApplicationServices

/// Thin wrapper over an Accessibility window element (`AXUIElement`).
/// All geometry is in AX global coordinates: origin at the top-left of the primary display.
final class WindowElement {
    let element: AXUIElement
    let pid: pid_t

    init(element: AXUIElement, pid: pid_t) {
        self.element = element
        self.pid = pid
    }

    convenience init?(element: AXUIElement) {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return nil }
        self.init(element: element, pid: pid)
    }

    // MARK: Attributes

    func rawAttribute(_ name: String) -> CFTypeRef? {
        AXHelpers.attribute(element, name)
    }

    var title: String { rawAttribute(kAXTitleAttribute) as? String ?? "" }
    var role: String? { rawAttribute(kAXRoleAttribute) as? String }
    var subrole: String? { rawAttribute(kAXSubroleAttribute) as? String }

    var position: CGPoint? {
        guard let value = AXHelpers.axValue(rawAttribute(kAXPositionAttribute)) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value, .cgPoint, &point) ? point : nil
    }

    var size: CGSize? {
        guard let value = AXHelpers.axValue(rawAttribute(kAXSizeAttribute)) else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value, .cgSize, &size) ? size : nil
    }

    var frame: CGRect? {
        guard let p = position, let s = size else { return nil }
        return CGRect(origin: p, size: s)
    }

    var isMinimized: Bool { (rawAttribute(kAXMinimizedAttribute) as? Bool) ?? false }
    var isFullScreen: Bool { (rawAttribute("AXFullScreen") as? Bool) ?? false }

    /// Standard, document-like windows (excludes sheets, popovers, palettes, tooltips…).
    var isStandardWindow: Bool {
        guard role == (kAXWindowRole as String) else { return false }
        let sr = subrole
        return sr == nil || sr == (kAXStandardWindowSubrole as String)
    }

    var isResizable: Bool { isSettable(kAXSizeAttribute) }
    var isMovable: Bool { isSettable(kAXPositionAttribute) }

    private func isSettable(_ attribute: String) -> Bool {
        var settable: DarwinBoolean = false
        let err = AXUIElementIsAttributeSettable(element, attribute as CFString, &settable)
        return err == .success && settable.boolValue
    }

    var app: NSRunningApplication? { NSRunningApplication(processIdentifier: pid) }
    var appName: String { app?.localizedName ?? "Unknown App" }
    var bundleID: String? { app?.bundleIdentifier }

    /// True while the element still refers to an open window.
    var isAlive: Bool {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &value)
        return err != .invalidUIElement
    }

    // MARK: Mutation

    @discardableResult
    func setPosition(_ point: CGPoint) -> AXError {
        var p = point
        guard let value = AXValueCreate(.cgPoint, &p) else { return .failure }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
    }

    @discardableResult
    func setSize(_ size: CGSize) -> AXError {
        var s = size
        guard let value = AXValueCreate(.cgSize, &s) else { return .failure }
        return AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
    }

    func setMinimized(_ minimized: Bool) {
        AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, minimized as CFBoolean)
    }

    /// Brings the window to the front and makes its application active.
    func focus() {
        if isMinimized { setMinimized(false) }
        AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        app?.activate()
    }

    func raise() {
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
    }
}

extension WindowElement: Hashable {
    static func == (lhs: WindowElement, rhs: WindowElement) -> Bool {
        CFEqual(lhs.element, rhs.element)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(CFHash(element))
    }
}

enum AXHelpers {
    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    static func axValue(_ ref: CFTypeRef?) -> AXValue? {
        guard let ref, CFGetTypeID(ref) == AXValueGetTypeID() else { return nil }
        return (ref as! AXValue)
    }

    static func element(_ ref: CFTypeRef?) -> AXUIElement? {
        guard let ref, CFGetTypeID(ref) == AXUIElementGetTypeID() else { return nil }
        return (ref as! AXUIElement)
    }

    static func elements(_ ref: CFTypeRef?) -> [AXUIElement] {
        guard let array = ref as? [AnyObject] else { return [] }
        return array.compactMap { element($0 as CFTypeRef) }
    }

    static func describe(_ error: AXError) -> String {
        switch error {
        case .success: return "OK"
        case .apiDisabled: return "Accessibility permission is not granted"
        case .cannotComplete: return "the app is not responding"
        case .invalidUIElement: return "the window no longer exists"
        case .attributeUnsupported, .actionUnsupported, .notImplemented: return "the app doesn't support window positioning"
        case .illegalArgument: return "the app rejected the new size"
        default: return "the app refused the change (AXError \(error.rawValue))"
        }
    }
}
