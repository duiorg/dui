import ApplicationServices
import Foundation

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}

func str(_ e: AXUIElement, _ name: String) -> String {
    guard let v = attr(e, name) else { return "" }
    if let s = v as? String { return s }
    if let n = v as? NSNumber { return n.stringValue }
    return ""
}

func children(_ e: AXUIElement) -> [AXUIElement] {
    (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? []
}

func labelOf(_ e: AXUIElement) -> String {
    let d = str(e, kAXDescriptionAttribute)
    return d.isEmpty ? str(e, kAXTitleAttribute) : d
}

func describe(_ e: AXUIElement) -> String {
    var s = str(e, kAXRoleAttribute)
    let sub = str(e, kAXSubroleAttribute)
    if !sub.isEmpty { s += "/" + sub }
    let label = labelOf(e)
    if !label.isEmpty { s += " \"\(label)\"" }
    let value = str(e, kAXValueAttribute)
    if !value.isEmpty { s += " value=\"\(value)\"" }
    if (attr(e, kAXFocusedAttribute) as? Bool) == true { s += " focused" }
    if (attr(e, kAXSelectedAttribute) as? Bool) == true { s += " selected" }
    if (attr(e, kAXEnabledAttribute) as? Bool) == false { s += " disabled" }
    return s
}

func dump(_ e: AXUIElement, _ depth: Int, _ out: inout [String]) {
    out.append(String(repeating: "  ", count: depth) + describe(e))
    if depth > 30 { return }
    for c in children(e) { dump(c, depth + 1, &out) }
}

func find(_ e: AXUIElement, role: String, label: String) -> AXUIElement? {
    let r = str(e, kAXRoleAttribute)
    let l = labelOf(e)
    let v = str(e, kAXValueAttribute)
    if r == role && (l == label || (l.isEmpty && v == label)) { return e }
    for c in children(e) {
        if let f = find(c, role: role, label: label) { return f }
    }
    return nil
}

func window(_ app: AXUIElement) -> AXUIElement? {
    for _ in 0..<50 {
        if let ws = attr(app, kAXWindowsAttribute) as? [AXUIElement], let w = ws.first { return w }
        usleep(100_000)
    }
    return nil
}

var fails = 0
var received: [String: Int] = [:]
var observer: AXObserver?
let callback: AXObserverCallbackWithInfo = { _, _, note, info, _ in
    var key = note as String
    if let info = info as? [String: Any], let text = info["AXAnnouncementKey"] as? String { key += ":" + text }
    received[key, default: 0] += 1
}
func check(_ ok: Bool, _ what: String) {
    print(ok ? "ok   \(what)" : "FAIL \(what)")
    if !ok { fails += 1 }
}

let args = CommandLine.arguments
guard args.count >= 3, let pid = pid_t(args[1]) else {
    print("usage: axprobe <pid> <steps...>")
    exit(2)
}
guard AXIsProcessTrusted() else {
    print("FAIL the terminal is not trusted for accessibility (System Settings > Privacy & Security > Accessibility)")
    exit(1)
}
let app = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(app, 3)
guard let win = window(app) else {
    print("FAIL no window")
    exit(1)
}

func tree() -> String {
    var lines: [String] = []
    dump(win, 0, &lines)
    return lines.joined(separator: "\n")
}

func target(_ spec: String) -> AXUIElement? {
    let parts = spec.split(separator: ":", maxSplits: 1).map(String.init)
    for _ in 0..<20 {
        if let e = find(win, role: parts[0], label: parts[1]) { return e }
        usleep(50_000)
    }
    return nil
}

for step in args[2...] {
    let parts = step.split(separator: "=", maxSplits: 1).map(String.init)
    let cmd = parts[0]
    let arg = parts.count > 1 ? parts[1] : ""
    switch cmd {
    case "dump":
        print(tree())
    case "expect":
        var t = ""
        for _ in 0..<20 {
            t = tree()
            if t.contains(arg) { break }
            usleep(50_000)
        }
        check(t.contains(arg), "expect \(arg)")
    case "focused":
        var got = ""
        for _ in 0..<20 {
            if let f = attr(app, kAXFocusedUIElementAttribute) {
                got = describe(f as! AXUIElement)
                if got.contains(arg) { break }
            }
            usleep(50_000)
        }
        check(got.contains(arg), "focused \(arg) (got \(got))")
    case "press", "inc", "dec":
        let action = cmd == "press" ? kAXPressAction : cmd == "inc" ? kAXIncrementAction : kAXDecrementAction
        if let e = target(arg) {
            check(AXUIElementPerformAction(e, action as CFString) == .success, "\(cmd) \(arg)")
        } else {
            check(false, "\(cmd) \(arg) (not found)")
        }
    case "focus":
        if let e = target(arg) {
            check(AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success, "focus \(arg)")
        } else {
            check(false, "focus \(arg) (not found)")
        }
    case "set":
        let kv = arg.split(separator: "|", maxSplits: 1).map(String.init)
        if let e = target(kv[0]) {
            check(AXUIElementSetAttributeValue(e, kAXValueAttribute as CFString, kv[1] as CFString) == .success, "set \(arg)")
        } else {
            check(false, "set \(arg) (not found)")
        }
    case "attrs":
        if let e = target(arg) {
            var names: CFArray?
            AXUIElementCopyAttributeNames(e, &names)
            for n in (names as? [String]) ?? [] { print("  \(n) = \(attr(e, n).map { "\($0)" } ?? "nil")") }
        } else {
            check(false, "attrs \(arg) (not found)")
        }
    case "actions":
        if let e = target(arg) {
            var names: CFArray?
            AXUIElementCopyActionNames(e, &names)
            print("actions \(arg): \((names as? [String]) ?? [])")
        }
    case "frame":
        if let e = target(arg), let v = attr(e, "AXFrame") {
            var r = CGRect.zero
            AXValueGetValue(v as! AXValue, .cgRect, &r)
            let wf = attr(win, "AXFrame")
            var w = CGRect.zero
            if let wf = wf { AXValueGetValue(wf as! AXValue, .cgRect, &w) }
            print("frame \(arg): \(r) window \(w)")
            check(r.width > 0 && w.contains(r), "frame of \(arg) inside window")
        } else {
            check(false, "frame \(arg)")
        }
    case "hit":
        if let e = target(arg), let v = attr(e, "AXFrame") {
            var r = CGRect.zero
            AXValueGetValue(v as! AXValue, .cgRect, &r)
            var h: AXUIElement?
            AXUIElementCopyElementAtPosition(app, Float(r.midX), Float(r.midY), &h)
            let got = h.map(describe) ?? "nil"
            check(got.contains(arg.split(separator: ":")[1]), "hit test \(arg) (got \(got))")
        }
    case "watch":
        if observer == nil {
            AXObserverCreateWithInfoCallback(pid, callback, &observer)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(observer!), .defaultMode)
        }
        AXObserverAddNotification(observer!, app, arg as CFString, nil)
        received = [:]
    case "notified":
        let deadline = Date().addingTimeInterval(1.5)
        while Date() < deadline && !received.keys.contains(where: { $0.hasPrefix(arg) }) {
            CFRunLoopRunInMode(.defaultMode, 0.05, false)
        }
        check(received.keys.contains(where: { $0.hasPrefix(arg) }), "notified \(arg) (got \(received.keys.sorted()))")
        received = [:]
    case "sleep":
        usleep(UInt32((Int(arg) ?? 100) * 1000))
    default:
        print("unknown step \(cmd)")
        fails += 1
    }
}
print("done: \(fails) failed")
exit(fails > 0 ? 1 : 0)
