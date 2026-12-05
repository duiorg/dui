import AppKit
// tests/mac/vm.nu setup runs this in the VM before suspending it, through Accessibility: it closes the
// Finder window and the notification the image shows at login, which would sit over the test windows.
func get(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
    var v: CFTypeRef?
    AXUIElementCopyAttributeValue(e, name as CFString, &v)
    return v
}
func app(_ id: String) -> AXUIElement? {
    NSRunningApplication.runningApplications(withBundleIdentifier: id).first.map { AXUIElementCreateApplication($0.processIdentifier) }
}
// Presses each item's Close action, the one a notification shows on hover.
func closeAlerts(_ e: AXUIElement) {
    if get(e, "AXSubrole") as? String == "AXNotificationCenterAlert" {
        var names: CFArray?
        AXUIElementCopyActionNames(e, &names)
        for name in names as? [String] ?? [] where name.hasPrefix("Name:Close") {
            AXUIElementPerformAction(e, name as CFString)
        }
    }
    for child in get(e, "AXChildren") as? [AXUIElement] ?? [] { closeAlerts(child) }
}
if let finder = app("com.apple.finder") {
    for window in get(finder, "AXWindows") as? [AXUIElement] ?? [] {
        if let button = get(window, "AXCloseButton") { AXUIElementPerformAction(button as! AXUIElement, "AXPress" as CFString) }
    }
}
if let center = app("com.apple.notificationcenterui") { closeAlerts(center) }
