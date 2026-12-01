// `lyskant` — command line for Lyskant and supported RGB mousepads.
// With the menu bar app running, commands go to the app; otherwise colour commands drive pads directly.
import AppKit

let args = Array(CommandLine.arguments.dropFirst())
let usage = """
lyskant — control RGB mousepads and send light signals

Colour
  lyskant <color> [color2]          set the pad (two colours = one per half)
  lyskant off | on
  lyskant solid|breathing|rainbow|wave
  lyskant brightness <0-100>

Signals (needs the Lyskant app)
  lyskant signal <name> <color> [pulse|breathe|flash|think|solid] [ttl seconds]
  lyskant clear [name]
  lyskant timer <minutes> | lyskant timer stop
  lyskant notify <claude|codex> <done|input|error|think>

Setup
  lyskant devices                   connected and supported pads
  lyskant setup claude              add Lyskant hooks to Claude Code
  lyskant setup codex               add Lyskant to Codex notify (keeps yours)
  lyskant state                     print the app's state

Colours: hex (ff0080), r,g,b (255,0,128) or a name (red, blue, purple, …)
"""

let appRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: Brand.appBundleID).isEmpty
/// Absolute path of this binary (argv[0] may be a bare name found via $PATH).
let me = (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])).resolvingSymlinksInPath().path

func tellApp(_ msg: String) {
    DistributedNotificationCenter.default().postNotificationName(Brand.signal, object: msg, userInfo: nil, deliverImmediately: true)
    usleep(20_000)
}

func query(_ cmd: String, _ p: [String: String]) -> String {
    var c = URLComponents()
    c.queryItems = p.map { URLQueryItem(name: $0.key, value: $0.value) }
    return cmd + "?" + (c.percentEncodedQuery ?? "")
}

func fail(_ m: String) -> Never { FileHandle.standardError.write((m + "\n").data(using: .utf8)!); exit(1) }

func needApp() { if !appRunning { fail("Lyskant isn't running. Open ~/Applications/Lyskant.app first.") } }

func direct(_ a: RGB, _ b: RGB) {
    let drivers = DeviceRegistry.connectedDrivers()
    guard !drivers.isEmpty else { fail("No supported pad found. Run `lyskant devices` to see supported models.") }
    for d in drivers {
        do { try d.set([RGB].split(a, b, zones: d.spec.zones)); print("\(d.spec.name): \(a.hex) \(b.hex)") }
        catch { print("\(d.spec.name): \(error)") }
    }
}

// MARK: Setup helpers

func setupClaude() {
    let path = NSString(string: "~/.claude/settings.json").expandingTildeInPath
    var root: [String: Any] = [:]
    if let d = FileManager.default.contents(atPath: path) {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { fail("Couldn't parse \(path); not touching it.") }
        root = j
        try? FileManager.default.copyItem(atPath: path, toPath: path + ".bak-lyskant")
    }
    var hooks = root["hooks"] as? [String: Any] ?? [:]
    let events = ["Stop": "done", "StopFailure": "error", "Notification": "input", "PermissionRequest": "input",
                  "UserPromptSubmit": "think", "PostToolUse": "think"]
    var changed = 0
    func isOurs(_ cmd: String) -> Bool { cmd.contains("notify") && (cmd.contains("lyskant") || cmd.contains("/prism\"") || cmd.hasPrefix("prism ")) }
    for (event, what) in events {
        var groups = hooks[event] as? [[String: Any]] ?? []
        let ours = "\"\(me)\" notify claude \(what)"
        let already = groups.contains { (($0["hooks"] as? [[String: Any]]) ?? []).contains { ($0["command"] as? String) == ours } }
        if already { continue }
        // Drop older Lyskant/PrismBar hooks, keep everything else the user has.
        groups = groups.compactMap { g in
            var g = g
            let kept = ((g["hooks"] as? [[String: Any]]) ?? []).filter { !isOurs($0["command"] as? String ?? "") }
            if kept.isEmpty { return nil }
            g["hooks"] = kept
            return g
        }
        groups.append(["hooks": [["type": "command", "command": ours, "timeout": 5]]])
        hooks[event] = groups
        changed += 1
    }
    root["hooks"] = hooks
    let data = try! JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    FileManager.default.createFile(atPath: path, contents: data)
    print(changed == 0 ? "Claude Code is already connected." : "Connected Claude Code (\(changed) hooks set in \(path)).")
}

let codexSaved = NSString(string: "~/.config/lyskant/codex-notify-original.json").expandingTildeInPath

func setupCodex() {
    let path = NSString(string: "~/.codex/config.toml").expandingTildeInPath
    let text = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
    var lines = text.components(separatedBy: "\n")
    let firstTable = lines.firstIndex { $0.trimmingCharacters(in: .whitespaces).hasPrefix("[") } ?? lines.count
    let ours = "notify = [\"\(me)\", \"codex-notify\"]"
    if let i = lines[..<firstTable].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("notify") }) {
        if lines[i].contains("codex-notify") {
            if lines[i] == ours { print("Codex is already connected."); return }
            lines[i] = ours   // re-point at this binary, keep the saved original command
            try! lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
            print("Updated the Codex connection to \(me).")
            return
        }
        // Keep the user's existing notify command and chain it.
        // Pull the quoted strings out of `notify = ["a", "b"]`.
        let strings = lines[i].split(separator: "\"", omittingEmptySubsequences: false)
            .enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) }
        try? FileManager.default.createDirectory(atPath: (codexSaved as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: codexSaved, contents: try! JSONSerialization.data(withJSONObject: strings))
        lines[i] = ours
    } else {
        lines.insert(ours, at: 0)
    }
    if FileManager.default.fileExists(atPath: path) { try? FileManager.default.copyItem(atPath: path, toPath: path + ".bak-lyskant") }
    try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try! lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
    print("Connected Codex. Your previous notify command (if any) still runs first.")
}

/// Invoked by Codex: run the user's original notify command, then signal the pad.
func codexNotify(_ rest: [String]) {
    if let d = FileManager.default.contents(atPath: codexSaved),
       let orig = try? JSONSerialization.jsonObject(with: d) as? [String], let exe = orig.first {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = Array(orig.dropFirst()) + rest
        try? p.run()
    }
    let payload = rest.last.flatMap { $0.data(using: .utf8) }.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    let type = payload?["type"] as? String ?? "agent-turn-complete"
    if appRunning && type == "agent-turn-complete" { tellApp("codex done") }
}

// MARK: Dispatch

guard let first = args.first, !["-h", "--help", "help"].contains(first) else { print(usage); exit(0) }
let rest = Array(args.dropFirst())

switch first {
case "notify":
    // Hooks must never fail or slow the agent down: silently no-op without the app.
    if appRunning && !rest.isEmpty { tellApp(rest.joined(separator: " ")) }
case "codex-notify":
    codexNotify(rest)
case "setup":
    switch rest.first {
    case "claude": setupClaude()
    case "codex": setupCodex()
    default: fail("usage: lyskant setup claude|codex")
    }
case "devices":
    let connected = DeviceRegistry.connectedDrivers()
    print(connected.isEmpty ? "Connected: none" : "Connected:")
    for d in connected { print("  ● \(d.spec.name) — \(d.spec.zones) zone(s), \(d.spec.support.rawValue)") }
    print("\nSupported:")
    for s in DeviceRegistry.all {
        let ids = s.productIDs.map { String(format: "%04x:%04x", s.vendorID, $0) }.joined(separator: ", ")
        print("  \(s.support == .verified ? "✓" : "·") \(s.name) — \(s.zones) zone(s) [\(ids)]")
    }
case "signal":
    needApp()
    guard rest.count >= 2 else { fail("usage: lyskant signal <name> <color> [pattern] [ttl]") }
    var p = ["name": rest[0], "color": rest[1]]
    if rest.count > 2 { p["pattern"] = rest[2] }
    if rest.count > 3 { p["ttl"] = rest[3] }
    tellApp(query("signal", p))
case "clear":
    needApp()
    tellApp(query("clear", rest.first.map { ["name": $0] } ?? [:]))
case "timer", "focus":
    needApp()
    tellApp(query("timer", ["value": rest.first ?? "25"]))
case "state":
    needApp()
    print("Use: curl -s -H 'X-Lyskant: 1' localhost:47811/state")
case "brightness":
    needApp()
    tellApp(query("brightness", ["value": rest.first ?? "100"]))
case "on", "off":
    if appRunning { tellApp(query("power", ["value": first])) } else { direct(first == "off" ? .off : RGB(r: 255, g: 255, b: 255), first == "off" ? .off : RGB(r: 255, g: 255, b: 255)) }
case "solid", "breathing", "rainbow", "wave":
    if appRunning { tellApp(query("effect", ["name": first])) }
    else if first == "rainbow" || first == "wave" {
        let drivers = DeviceRegistry.connectedDrivers()
        guard !drivers.isEmpty else { fail("No supported pad found.") }
        let start = Date()
        while true {
            let h = Date().timeIntervalSince(start) / 6 * 360
            for d in drivers {
                let n = d.spec.zones
                try? d.set((0..<n).map { RGB.hue(h + (first == "wave" ? Double($0) * 360 / Double(max(n, 2)) : 0)) })
            }
            usleep(33_000)
        }
    } else { fail("Open Lyskant for \(first).") }
default:
    guard let a = RGB(first) else { print("Unknown command or colour: \(first)\n"); print(usage); exit(1) }
    let b = rest.first.flatMap(RGB.init) ?? a
    if appRunning { tellApp(query("color", ["hex": a.hex, "hex2": b.hex])); print("Lyskant: \(a.hex) \(b.hex)") }
    else { direct(a, b) }
}
