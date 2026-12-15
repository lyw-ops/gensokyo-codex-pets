import AppKit
import ApplicationServices

/// The real door to Skydive: LaunchServices to bring it up, the public accessibility API to read its
/// Session menu and its Instructions field. No private service, no session store, no keystrokes,
/// no pasteboard. Never called on the main thread: every accessibility call is a blocking round trip.
///
/// Local implementation evidence (Skydive 26.1213, this Mac, 2026-12-15), not a documented interface:
/// the Session menu holds "Show/Hide Composer", "Start Voice"/"Stop Voice" and "Stop Skydive"; the
/// "Skydive Launcher" window holds a text area described as "Instructions". If any of that is not
/// found the door reports it as not readable and the handoff falls back to a manual paste.
final class SkydiveAX: SkydiveDoor {
    static let bundleID = "com.openai.sky.dive"
    static let sessionMenu = "Session", showComposer = "Show Composer", startVoice = "Start Voice", stopTask = "Stop Skydive"
    static let fieldDescription = "Instructions"

    var runningApp: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).first { !$0.isTerminated }
    }
    var bundleURL: URL? {
        if let url = runningApp?.bundleURL { return url }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) { return url }
        // Where Codex keeps it on this Mac; taken only if the bundle there really is Skydive.
        let local = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/skydive/Skydive.app")
        return Bundle(url: local)?.bundleIdentifier == Self.bundleID ? local : nil
    }
    static var trusted: Bool { AXIsProcessTrusted() }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
    private func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }
    private func root() -> AXUIElement? {
        guard Self.trusted, let app = runningApp else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 1)
        return element
    }
    private func sessionItems(_ root: AXUIElement) -> [(title: String, enabled: Bool, element: AXUIElement)]? {
        guard let bar = attribute(root, kAXMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return nil }
        for item in children(bar as! AXUIElement) where attribute(item, kAXTitleAttribute) as? String == Self.sessionMenu {
            return children(item).flatMap(children).map {
                (attribute($0, kAXTitleAttribute) as? String ?? "", attribute($0, kAXEnabledAttribute) as? Bool ?? false, $0)
            }
        }
        return nil
    }
    /// The Instructions field and the window it sits in. A bounded walk: an unexpected tree is given up on.
    private func field(_ root: AXUIElement) -> (field: AXUIElement, window: AXUIElement)? {
        var budget = 600
        func find(_ element: AXUIElement, _ depth: Int) -> AXUIElement? {
            budget -= 1
            guard depth <= 12, budget > 0 else { return nil }
            if attribute(element, kAXRoleAttribute) as? String == kAXTextAreaRole,
               attribute(element, kAXDescriptionAttribute) as? String == Self.fieldDescription { return element }
            for child in children(element) { if let hit = find(child, depth + 1) { return hit } }
            return nil
        }
        for window in attribute(root, kAXWindowsAttribute) as? [AXUIElement] ?? [] {
            if let hit = find(window, 0) { return (hit, window) }
        }
        return nil
    }

    func look() -> SkydiveSight {
        var sight = SkydiveSight()
        let app = runningApp
        sight.installed = app != nil || bundleURL != nil
        sight.running = app != nil
        sight.trusted = Self.trusted
        guard let root = root() else { return sight }
        if let items = sessionItems(root), let stop = items.first(where: { $0.title == Self.stopTask }) {
            sight.menuReadable = true
            // Only a menu that offers "Start Voice" proves no voice session is on.
            sight.voice = !items.contains { $0.title == Self.startVoice }
            sight.stoppable = stop.enabled
        }
        if let found = field(root) {
            sight.composer = true
            sight.draft = attribute(found.field, kAXValueAttribute) as? String
            var settable: DarwinBoolean = false
            AXUIElementIsAttributeSettable(found.field, kAXValueAttribute as CFString, &settable)
            sight.writable = settable.boolValue
        }
        return sight
    }

    func summon() -> Bool {
        guard let url = bundleURL else { return false }
        let done = DispatchSemaphore(value: 0)
        var opened = false
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { app, _ in
            opened = app != nil; done.signal()
        }
        return done.wait(timeout: .now() + 6) == .success && opened
    }

    func showComposer() -> Bool {
        guard let root = root(), let item = sessionItems(root)?.first(where: { $0.title == Self.showComposer }), item.enabled else { return false }
        return AXUIElementPerformAction(item.element, kAXPressAction as CFString) == .success
    }

    func write(_ text: String) -> Bool {
        guard let root = root(), let found = field(root),
              attribute(found.field, kAXValueAttribute) as? String == "" else { return false }
        return AXUIElementSetAttributeValue(found.field, kAXValueAttribute as CFString, text as CFString) == .success
    }

    func erase(expecting: String) -> Bool {
        guard !expecting.isEmpty, let root = root(), let found = field(root),
              attribute(found.field, kAXValueAttribute) as? String == expecting else { return false }
        guard AXUIElementSetAttributeValue(found.field, kAXValueAttribute as CFString, "" as CFString) == .success else { return false }
        Thread.sleep(forTimeInterval: 0.2)
        return attribute(found.field, kAXValueAttribute) as? String == ""
    }

    func focus() {
        guard let app = runningApp else { return }
        app.activate(options: [])
        guard let root = root(), let found = field(root) else { return }
        AXUIElementPerformAction(found.window, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(found.field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    }

    func wait(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds) }

    /// Where Skydive's own window is, in AppKit screen coordinates, so her panel can stay out of its way.
    func launcherFrame() -> NSRect? {
        guard let root = root(), let found = field(root),
              let position = attribute(found.window, kAXPositionAttribute), let size = attribute(found.window, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID(),
              let primary = NSScreen.screens.first else { return nil }
        var origin = CGPoint.zero, extent = CGSize.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &origin); AXValueGetValue(size as! AXValue, .cgSize, &extent)
        return NSRect(x: origin.x, y: primary.frame.maxY - origin.y - extent.height, width: extent.width, height: extent.height)
    }

    /// `ReimuPetSkydivePreview --skydive-state`: what the door sees right now, without the field's text.
    static func report() -> [String: Any] {
        let door = SkydiveAX(), sight = door.look()
        return ["installed": sight.installed, "running": sight.running, "trusted": sight.trusted,
                "menu_readable": sight.menuReadable, "voice_or_unknown": sight.voice, "stoppable": sight.stoppable,
                "composer": sight.composer, "draft_chars": sight.draft.map { $0.count } ?? -1, "writable": sight.writable,
                "bundle": door.bundleURL?.path ?? ""]
    }
}
