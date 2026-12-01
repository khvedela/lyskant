// Integrations: each one turns something happening on the Mac into signals.
import AppKit
import ApplicationServices
import CoreAudio
import CoreMediaIO
import EventKit
import IOKit.ps
import Network

// MARK: - Catalogue (drives the Signals page)

enum IntegrationID: String, CaseIterable, Identifiable {
    case claude, codex, slack, teams, chatgpt, messages, mail, discord, whatsapp, telegram
    case otherApps, onAir, calendar, battery, lockScreen, localAPI
    var id: String { rawValue }
}

struct Integration {
    let id: IntegrationID
    let name: String
    let detail: String
    let color: RGB
    let symbol: String
    var bundleID: String? = nil
    var needs: Permission = .none
    var group: Group

    enum Permission { case none, accessibility, calendar }
    enum Group: String, CaseIterable { case agents = "AI agents", chat = "Messages", mac = "Your Mac", developer = "Developers" }

    static let all: [Integration] = [
        Integration(id: .claude, name: "Claude Code", detail: "Shimmers while working, green when done, amber when it needs you",
                    color: RGB(r: 255, g: 110, b: 50), symbol: "sparkle", group: .agents),
        Integration(id: .codex, name: "Codex", detail: "Teal pulse when a turn ends; shares the pad with Claude",
                    color: RGB(r: 0, g: 230, b: 200), symbol: "chevron.left.forwardslash.chevron.right", group: .agents),
        Integration(id: .chatgpt, name: "ChatGPT", detail: "Soft pulse on new replies while it's in the background",
                    color: RGB(r: 120, g: 255, b: 170), symbol: "bubble.left.and.text.bubble.right",
                    bundleID: "com.openai.chat", needs: .accessibility, group: .agents),
        Integration(id: .slack, name: "Slack", detail: "Edge glows; brighter the more unread",
                    color: RGB(r: 190, g: 40, b: 255), symbol: "number", bundleID: "com.tinyspeck.slackmacgap",
                    needs: .accessibility, group: .chat),
        Integration(id: .teams, name: "Microsoft Teams", detail: "Indigo edge; stays quiet while you're in a call",
                    color: RGB(r: 80, g: 90, b: 255), symbol: "person.2.fill", bundleID: "com.microsoft.teams2",
                    needs: .accessibility, group: .chat),
        Integration(id: .messages, name: "Messages", detail: "Green edge for unread texts",
                    color: RGB(r: 0, g: 255, b: 70), symbol: "message.fill", bundleID: "com.apple.MobileSMS",
                    needs: .accessibility, group: .chat),
        Integration(id: .mail, name: "Mail", detail: "Blue edge for unread mail",
                    color: RGB(r: 0, g: 120, b: 255), symbol: "envelope.fill", bundleID: "com.apple.mail",
                    needs: .accessibility, group: .chat),
        Integration(id: .discord, name: "Discord", detail: "Blurple edge for mentions",
                    color: RGB(r: 90, g: 100, b: 255), symbol: "gamecontroller.fill", bundleID: "com.hnc.Discord",
                    needs: .accessibility, group: .chat),
        Integration(id: .whatsapp, name: "WhatsApp", detail: "Green edge for unread chats",
                    color: RGB(r: 30, g: 255, b: 100), symbol: "phone.bubble.fill", bundleID: "net.whatsapp.WhatsApp",
                    needs: .accessibility, group: .chat),
        Integration(id: .telegram, name: "Telegram", detail: "Sky-blue edge for unread chats",
                    color: RGB(r: 0, g: 170, b: 255), symbol: "paperplane.fill", bundleID: "ru.keepcoder.Telegram",
                    needs: .accessibility, group: .chat),
        Integration(id: .otherApps, name: "Any other app", detail: "Any Dock badge, in a colour taken from the app's icon",
                    color: RGB(r: 255, g: 255, b: 255), symbol: "app.badge.fill", needs: .accessibility, group: .chat),
        Integration(id: .onAir, name: "On Air", detail: "Red while your camera or mic is live; one edge keeps your colour",
                    color: RGB(r: 255, g: 0, b: 30), symbol: "video.fill", group: .mac),
        Integration(id: .calendar, name: "Meetings", detail: "Fills white over the last 5 minutes before a call",
                    color: RGB(r: 255, g: 255, b: 255), symbol: "calendar", needs: .calendar, group: .mac),
        Integration(id: .battery, name: "Low battery", detail: "Breathes red at 10% when unplugged",
                    color: RGB(r: 255, g: 30, b: 0), symbol: "battery.25", group: .mac),
        Integration(id: .lockScreen, name: "Lock & unlock", detail: "Dark when locked; replays what's waiting when you're back",
                    color: RGB(r: 200, g: 200, b: 255), symbol: "lock.fill", group: .mac),
        Integration(id: .localAPI, name: "Local API & Shortcuts", detail: "lyskant:// links and localhost:47811 for scripts, CI and Raycast",
                    color: RGB(r: 255, g: 200, b: 0), symbol: "terminal.fill", group: .developer),
    ]

    static func get(_ id: IntegrationID) -> Integration { all.first { $0.id == id }! }
}

// MARK: - Dock badges (Accessibility)

/// Reads unread counts from Dock tiles. One Accessibility permission covers every app.
final class DockBadgeReader {
    static var trusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// bundle id → (count, app URL)
    func read() -> [String: (count: Int, url: URL)] {
        guard Self.trusted,
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return [:] }
        let root = AXUIElementCreateApplication(dock.processIdentifier)
        var out: [String: (Int, URL)] = [:]
        for list in children(root) {
            for item in children(list) {
                var label: CFTypeRef?
                guard AXUIElementCopyAttributeValue(item, "AXStatusLabel" as CFString, &label) == .success,
                      let text = label as? String, !text.isEmpty else { continue }
                var urlRef: CFTypeRef?
                AXUIElementCopyAttributeValue(item, kAXURLAttribute as CFString, &urlRef)
                guard let url = urlRef as? URL ?? (urlRef as? NSURL) as URL?,
                      let bid = Bundle(url: url)?.bundleIdentifier else { continue }
                let digits = text.filter(\.isNumber)
                out[bid] = (Int(digits) ?? 1, url)   // "•" or "!" counts as 1
            }
        }
        return out
    }

    private func children(_ e: AXUIElement) -> [AXUIElement] {
        var v: CFTypeRef?
        AXUIElementCopyAttributeValue(e, kAXChildrenAttribute as CFString, &v)
        return v as? [AXUIElement] ?? []
    }

    /// Dominant saturated hue of an app icon, at full brightness (for "Any other app").
    static func iconColor(_ url: URL) -> RGB {
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        let side = 16
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return .init(r: 255, g: 255, b: 255) }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        icon.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        var bins = [Double](repeating: 0, count: 24)
        for x in 0..<side { for y in 0..<side {
            guard let c = rep.colorAt(x: x, y: y), c.alphaComponent > 0.5 else { continue }
            let s = c.saturationComponent, b = c.brightnessComponent
            guard s > 0.35, b > 0.3 else { continue }
            bins[Int(c.hueComponent * 23.99)] += s * b
        }}
        guard let best = bins.indices.max(by: { bins[$0] < bins[$1] }), bins[best] > 0 else { return RGB(r: 255, g: 255, b: 255) }
        return RGB.hue(Double(best) / 24 * 360 + 7.5)
    }
}

// MARK: - On Air (camera / microphone in use by any app)

enum OnAirDetector {
    static func cameraInUse() -> Bool {
        var addr = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(CMIOObjectID(kCMIOObjectSystemObject), &addr, 0, nil, &size) == 0, size > 0 else { return false }
        var ids = [CMIODeviceID](repeating: 0, count: Int(size) / MemoryLayout<CMIODeviceID>.size)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &addr, 0, nil, size, &used, &ids) == 0 else { return false }
        for id in ids {
            var a = CMIOObjectPropertyAddress(
                mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
                mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
            var running: UInt32 = 0
            if CMIOObjectGetPropertyData(id, &a, 0, nil, 4, &used, &running) == 0, running != 0 { return true }
        }
        return false
    }

    static func micInUse() -> Bool {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr else { return false }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids) == noErr else { return false }
        for id in ids {
            // Only devices with input streams.
            var sAddr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams,
                                                   mScope: kAudioDevicePropertyScopeInput,
                                                   mElement: kAudioObjectPropertyElementMain)
            var sSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &sAddr, 0, nil, &sSize) == noErr, sSize > 0 else { continue }
            var rAddr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                                                   mScope: kAudioObjectPropertyScopeGlobal,
                                                   mElement: kAudioObjectPropertyElementMain)
            var running: UInt32 = 0
            var rSize = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(id, &rAddr, 0, nil, &rSize, &running) == noErr, running != 0 { return true }
        }
        return false
    }
}

// MARK: - Battery

enum Battery {
    /// (percent, onBattery) for the internal battery, nil on desktops.
    static func state() -> (Int, Bool)? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let cur = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }
            let onBattery = d[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue
            return (cur * 100 / max, onBattery)
        }
        return nil
    }
}

// MARK: - Calendar

final class MeetingWatcher {
    let store = EKEventStore()
    private var firedStart = Set<String>()

    static var authorized: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func requestAccess(_ done: @escaping (Bool) -> Void) {
        store.requestFullAccessToEvents { ok, _ in DispatchQueue.main.async { done(ok) } }
    }

    private static let callHints = ["zoom.us", "meet.google", "teams.microsoft", "teams.live", "webex", "whereby", "facetime"]

    /// The next call-like event starting within `window` seconds (or that just started).
    func nextCall(within window: TimeInterval) -> EKEvent? {
        guard Self.authorized else { return nil }
        let now = Date()
        let pred = store.predicateForEvents(withStart: now.addingTimeInterval(-60), end: now.addingTimeInterval(window), calendars: nil)
        return store.events(matching: pred)
            .filter { !$0.isAllDay && $0.startDate.timeIntervalSince(now) > -60 }
            .filter { e in
                if e.hasAttendees || e.url != nil { return true }
                let text = [e.location, e.notes].compactMap { $0?.lowercased() }.joined(separator: " ")
                return Self.callHints.contains { text.contains($0) }
            }
            .min { $0.startDate < $1.startDate }
    }

    /// True once per event when it reaches T-0.
    func shouldFireStart(_ e: EKEvent) -> Bool {
        let key = (e.eventIdentifier ?? "") + "\(e.startDate.timeIntervalSince1970)"
        guard e.startDate <= Date(), !firedStart.contains(key) else { return false }
        firedStart.insert(key)
        return true
    }
}

// MARK: - Local API (localhost only)

/// Tiny HTTP server on 127.0.0.1. Every request must carry the header `X-Lyskant: 1`:
/// browsers can't add custom headers to cross-site requests without a CORS preflight
/// (which we never answer), so web pages can't poke your pad.
final class LocalServer {
    static let port: UInt16 = 47811
    private var listener: NWListener?
    var handler: ((String, [String: String]) -> String)?

    func start() {
        guard listener == nil else { return }
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: Self.port)!)
        guard let l = try? NWListener(using: params) else { return }
        l.newConnectionHandler = { [weak self] c in self?.serve(c) }
        l.start(queue: .main)
        listener = l
    }

    func stop() { listener?.cancel(); listener = nil }

    private func serve(_ c: NWConnection) {
        c.start(queue: .main)
        c.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, _, _ in
            guard let self, let data, let req = String(data: data, encoding: .utf8) else { c.cancel(); return }
            let (status, body) = self.respond(req)
            let resp = "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
            c.send(content: resp.data(using: .utf8), completion: .contentProcessed { _ in c.cancel() })
        }
    }

    private func respond(_ req: String) -> (String, String) {
        let parts = req.components(separatedBy: "\r\n\r\n")
        let lines = parts[0].components(separatedBy: "\r\n")
        guard let first = lines.first?.split(separator: " "), first.count >= 2 else { return ("400 Bad Request", #"{"error":"bad request"}"#) }
        let hasHeader = lines.dropFirst().contains { $0.lowercased().hasPrefix("x-lyskant:") }
        guard hasHeader else { return ("403 Forbidden", #"{"error":"add header X-Lyskant: 1"}"#) }
        guard first[0] == "POST" || first[0] == "GET" else { return ("405 Method Not Allowed", #"{"error":"use POST"}"#) }
        var comps = URLComponents(string: "http://localhost" + first[1])
        var params: [String: String] = [:]
        comps?.queryItems?.forEach { params[$0.name] = $0.value ?? "" }
        if parts.count > 1, !parts[1].isEmpty {
            comps = URLComponents(string: "http://x/?" + parts[1].trimmingCharacters(in: .whitespacesAndNewlines))
            comps?.queryItems?.forEach { params[$0.name] = $0.value ?? "" }
        }
        let cmd = (URLComponents(string: "http://localhost" + first[1])?.path ?? "/").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let result = handler?(cmd, params) ?? #"{"error":"not ready"}"#
        return (result.contains("\"error\"") ? "400 Bad Request" : "200 OK", result)
    }
}
