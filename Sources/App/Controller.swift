// App state, device management, integrations and the render loop.
import AppKit
import SwiftUI
import IOKit.hid
import ServiceManagement

enum Effect: String, CaseIterable, Identifiable {
    case solid = "Solid", breathing = "Breathing", rainbow = "Rainbow", wave = "Wave"
    var id: Self { self }
    var label: String { self == .breathing ? "Breathe" : rawValue }
    var symbol: String {
        switch self {
        case .solid: return "circle.fill"
        case .breathing: return "lungs.fill"
        case .rainbow: return "rainbow"
        case .wave: return "water.waves"
        }
    }
}

struct Preset: Identifiable {
    let name: String, a: RGB, b: RGB
    var id: String { name }
    init(_ name: String, _ a: RGB, _ b: RGB? = nil) { self.name = name; self.a = a; self.b = b ?? a }
}

let presets: [Preset] = [
    Preset("Red", RGB(r: 255, g: 0, b: 0)),
    Preset("Orange", RGB(r: 255, g: 80, b: 0)),
    Preset("Yellow", RGB(r: 255, g: 190, b: 0)),
    Preset("Green", RGB(r: 0, g: 255, b: 40)),
    Preset("Cyan", RGB(r: 0, g: 255, b: 220)),
    Preset("Blue", RGB(r: 0, g: 40, b: 255)),
    Preset("Purple", RGB(r: 128, g: 0, b: 255)),
    Preset("Pink", RGB(r: 255, g: 0, b: 128)),
    Preset("White", RGB(r: 255, g: 255, b: 255)),
    Preset("Warm White", RGB(r: 255, g: 150, b: 60)),
    Preset("Sunset", RGB(r: 255, g: 60, b: 0), RGB(r: 160, g: 0, b: 255)),
    Preset("Ocean", RGB(r: 0, g: 40, b: 255), RGB(r: 0, g: 255, b: 200)),
    Preset("Neon", RGB(r: 255, g: 0, b: 160), RGB(r: 0, g: 220, b: 255)),
]

/// Live colours for the hero preview (separate object so only the hero redraws at 30 fps).
final class FrameModel: ObservableObject {
    @Published var zones: [RGB] = [.off, .off]
}

struct ConnectedPad: Identifiable {
    let id: String
    let name: String
    let zones: Int
    let support: Support
    let layout: ZoneLayout
}

final class AppController: NSObject, NSApplicationDelegate, ObservableObject {
    private let defaults = UserDefaults.standard
    private var ready = false

    // Ambient design
    @Published var zone1 = RGB(r: 128, g: 0, b: 255) { didSet { changed() } }
    @Published var zone2 = RGB(r: 128, g: 0, b: 255) { didSet { changed() } }
    @Published var effect = Effect.solid { didSet { changed() } }
    @Published var speed = 1.0 { didSet { changed() } }
    @Published var brightness = 1.0 { didSet { changed() } }
    @Published var isOn = true { didSet { changed() } }

    // Integrations
    @Published var enabled: Set<IntegrationID> = [.claude, .codex, .slack, .teams, .chatgpt, .messages, .discord,
                                                   .whatsapp, .telegram, .onAir, .battery, .lockScreen, .localAPI] { didSet { changed(); integrationsChanged() } }
    @Published var includeMic = true { didSet { changed() } }
    @Published var quietHours = false { didSet { engine.quietHours = quietHours; changed() } }
    @Published private(set) var activeSignals: [Signal] = []
    @Published private(set) var pads: [ConnectedPad] = []
    @Published private(set) var badgeTrusted = DockBadgeReader.trusted
    @Published private(set) var calendarAuthorized = MeetingWatcher.authorized
    @Published private(set) var timerEnd: Date?

    @Published var page = Page.main
    let frame = FrameModel()
    let engine = SignalEngine()

    private var statusItem: NSStatusItem!
    private var panel: GlassPanel!
    private var hid: IOHIDManager!
    private var drivers: [String: LightingDriver] = [:]
    private var lastSent: [String: [RGB]] = [:]
    private var lastSentAt: [String: Date] = [:]
    private var renderTimer: Timer?
    private var pollTimer: Timer?
    private var pollTick = 0
    private let epoch = Date()
    private let badges = DockBadgeReader()
    private let meetings = MeetingWatcher()
    private let server = LocalServer()
    private var lastBadge: [String: Int] = [:]
    private var iconColors: [String: RGB] = [:]
    private var wasOnAir = false
    private var timerTotal: TimeInterval = 0

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ note: Notification) {
        load()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        statusItem.button?.setAccessibilityLabel("Lyskant")
        panel = GlassPanel(content: PanelView(pad: self, frame: frame, onSize: { [weak self] in self?.panel.fit($0) }))
        panel.onShow = { [weak self] in
            self?.badgeTrusted = DockBadgeReader.trusted
            self?.calendarAuthorized = MeetingWatcher.authorized
            self?.resend()
        }
        updateIcon()

        engine.quietHours = quietHours
        engine.onChange = { [weak self] in self?.signalsChanged() }
        server.handler = { [weak self] cmd, p in self?.command(cmd, p) ?? "{}" }

        setupHID()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(onSignal(_:)), name: Brand.signal, object: nil,
            suspensionBehavior: .deliverImmediately)
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(onLock), name: .init("com.apple.screenIsLocked"), object: nil)
        dnc.addObserver(self, selector: #selector(onUnlock), name: .init("com.apple.screenIsUnlocked"), object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(onWake), name: NSWorkspace.didWakeNotification, object: nil)
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(onURL(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))

        if !defaults.bool(forKey: "didAutoRegisterLogin") {
            try? SMAppService.mainApp.register()
            defaults.set(true, forKey: "didAutoRegisterLogin")
        }
        ready = true
        integrationsChanged()
        refresh()
    }

    @objc private func togglePanel() {
        guard let button = statusItem.button else { return }
        panel.isVisible ? panel.dismiss() : panel.show(below: button)
    }

    // MARK: Persistence

    private func load() {
        // One-time migration from the app's previous name.
        if defaults.object(forKey: "zone1") == nil, let old = UserDefaults(suiteName: "dev.prismbar.app") {
            for k in ["zone1", "zone2", "effect", "speed", "brightness", "isOn", "includeMic", "quietHours",
                      "integrations", "claudeAlerts", "didAutoRegisterLogin"] {
                if let v = old.object(forKey: k) { defaults.set(v, forKey: k) }
            }
        }
        if let s = defaults.string(forKey: "zone1"), let c = RGB(s) { zone1 = c }
        if let s = defaults.string(forKey: "zone2"), let c = RGB(s) { zone2 = c }
        if let s = defaults.string(forKey: "effect"), let e = Effect(rawValue: s) { effect = e }
        if defaults.object(forKey: "speed") != nil { speed = defaults.double(forKey: "speed") }
        if defaults.object(forKey: "brightness") != nil { brightness = defaults.double(forKey: "brightness") }
        if defaults.object(forKey: "isOn") != nil { isOn = defaults.bool(forKey: "isOn") }
        if defaults.object(forKey: "includeMic") != nil { includeMic = defaults.bool(forKey: "includeMic") }
        if defaults.object(forKey: "quietHours") != nil { quietHours = defaults.bool(forKey: "quietHours") }
        if let list = defaults.array(forKey: "integrations") as? [String] {
            enabled = Set(list.compactMap(IntegrationID.init(rawValue:)))
        } else if defaults.object(forKey: "claudeAlerts") != nil, !defaults.bool(forKey: "claudeAlerts") {
            enabled.remove(.claude)  // migrate the old single toggle
        }
    }

    private func changed() {
        guard ready else { return }
        defaults.set(zone1.hex, forKey: "zone1")
        defaults.set(zone2.hex, forKey: "zone2")
        defaults.set(effect.rawValue, forKey: "effect")
        defaults.set(speed, forKey: "speed")
        defaults.set(brightness, forKey: "brightness")
        defaults.set(isOn, forKey: "isOn")
        defaults.set(includeMic, forKey: "includeMic")
        defaults.set(quietHours, forKey: "quietHours")
        defaults.set(enabled.map(\.rawValue).sorted(), forKey: "integrations")
        updateIcon()
        refresh()
    }

    private func batch(_ body: () -> Void) {
        ready = false
        body()
        ready = true
        changed()
    }

    // MARK: Ambient design API (panel)

    func apply(_ p: Preset) {
        batch {
            zone1 = p.a; zone2 = p.b
            if effect == .rainbow || effect == .wave { effect = .solid }
            isOn = true
        }
    }

    func setColor(_ c: RGB, zone: Int) {
        batch {
            if zone != 2 { zone1 = c }
            if zone != 1 { zone2 = c }
            if effect == .rainbow || effect == .wave { effect = .solid }
            isOn = true
        }
    }

    func color(forZone zone: Int) -> RGB { zone == 2 ? zone2 : zone1 }
    var colorEffect: Bool { effect == .solid || effect == .breathing }
    func isSelected(_ p: Preset) -> Bool { colorEffect && p.a == zone1 && p.b == zone2 }
    var isCustom: Bool { colorEffect && !presets.contains(where: isSelected) }

    var title: String {
        if pads.count > 1 { return "\(pads.count) pads" }
        return pads.first?.name ?? "Lyskant"
    }

    var statusText: String {
        if let s = activeSignals.first(where: { $0.layer == .interrupt }) ?? activeSignals.first { return s.title }
        if pads.isEmpty { return "No supported pad connected" }
        if !isOn { return "Off" }
        if quietHours { return "Quiet hours" }
        if !colorEffect { return effect.rawValue }
        let name = presets.first(where: isSelected)?.name ?? "Custom"
        return effect == .breathing ? "\(name), breathing" : name
    }

    var accent: RGB {
        if let s = activeSignals.first(where: { $0.layer == .interrupt }) { return s.color }
        if !colorEffect { return RGB(r: 255, g: 0, b: 160) }
        return zone1.luminance < 0.08 ? RGB(r: 255, g: 255, b: 255) : zone1
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            if newValue { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
            objectWillChange.send()
        }
    }

    func isEnabled(_ id: IntegrationID) -> Bool { enabled.contains(id) }
    func setEnabled(_ id: IntegrationID, _ on: Bool) {
        if on { enabled.insert(id) } else { enabled.remove(id) }
        let i = Integration.get(id)
        if on && i.needs == .accessibility && !DockBadgeReader.trusted { DockBadgeReader.requestTrust() }
        if on && i.needs == .calendar && !MeetingWatcher.authorized {
            meetings.requestAccess { [weak self] ok in self?.calendarAuthorized = ok }
        }
    }

    func dismiss(_ s: Signal) { engine.clear(s.id) }
    func dismissAll() { engine.clearAll() }

    func openAccessibilitySettings() {
        DockBadgeReader.requestTrust()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    // MARK: Test a source from the Signals page

    func test(_ id: IntegrationID) {
        let i = Integration.get(id)
        switch id {
        case .claude: agent("claude", "done")
        case .codex: agent("codex", "done")
        case .onAir:
            engine.post(Signal(id: "onair", title: "On Air (test)", color: i.color, pattern: .solid, layer: .glance,
                               priority: Priority.onAir, side: .allButSliver, ttl: 3))
        case .calendar:
            engine.post(Signal(id: "meeting", title: "Meeting in 2 min (test)", color: i.color, pattern: .fill(0.6),
                               layer: .glance, priority: Priority.meeting, side: .allButSliver, ttl: 3))
        case .battery:
            engine.post(Signal(id: "battery", title: "Battery 9% (test)", color: i.color, pattern: .breathe,
                               layer: .glance, priority: Priority.battery, side: .left, ttl: 3.2))
        case .lockScreen:
            engine.playRollCall()
        default:
            engine.post(Signal(id: "app.test", title: "\(i.name) (test)", color: i.color, pattern: .pulse(2),
                               layer: .interrupt, priority: Priority.chatRipple))
        }
    }

    // MARK: Focus timer

    func startTimer(minutes: Double) {
        timerTotal = minutes * 60
        timerEnd = Date().addingTimeInterval(timerTotal)
        updateTimer()
        refresh()
    }

    func stopTimer() {
        timerEnd = nil
        engine.clear("timer")
    }

    private func updateTimer() {
        guard let end = timerEnd else { return }
        let left = end.timeIntervalSinceNow
        if left <= 0 {
            timerEnd = nil
            engine.clear("timer")
            engine.post(Signal(id: "timer.done", title: "Focus done, take a break", color: RGB(r: 255, g: 255, b: 255),
                               pattern: .pulse(3), layer: .interrupt, priority: Priority.agentDone))
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in self?.engine.playRollCall() }
            return
        }
        let mins = Int((left / 60).rounded(.up))
        engine.post(Signal(id: "timer", title: "Focus · \(mins) min left", color: RGB(r: 255, g: 170, b: 80),
                           pattern: .fill(left / timerTotal), layer: .glance, priority: Priority.timer, side: .all))
    }

    // MARK: Devices (hot-plug aware, any number of pads)

    private func setupHID() {
        hid = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatchingMultiple(hid, DeviceRegistry.matchingDictionaries)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(hid, { ctx, _, _, device in
            Unmanaged<AppController>.fromOpaque(ctx!).takeUnretainedValue().attach(device)
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(hid, { ctx, _, _, device in
            Unmanaged<AppController>.fromOpaque(ctx!).takeUnretainedValue().detach(device)
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(hid, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(hid, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    private func key(_ d: IOHIDDevice) -> String {
        "\((IOHIDDeviceGetProperty(d, kIOHIDLocationIDKey as CFString) as? Int) ?? 0)"
    }

    private func attach(_ device: IOHIDDevice) {
        let k = key(device)
        guard drivers[k] == nil, let drv = DeviceRegistry.driver(for: device) else { return }
        drivers[k] = drv
        updatePads()
        integrationsChanged()
        resend()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.resend() }
    }

    private func detach(_ device: IOHIDDevice) {
        let k = key(device)
        guard let d = drivers[k], CFEqual(d.link.device, device) else { return }
        drivers[k] = nil
        lastSent[k] = nil
        updatePads()
    }

    private func updatePads() {
        pads = drivers.map { k, d in ConnectedPad(id: k, name: d.spec.name, zones: d.spec.zones, support: d.spec.support, layout: d.spec.layout) }
            .sorted { $0.name < $1.name }
        if frame.zones.count != previewZones { frame.zones = Array(repeating: .off, count: previewZones) }
        updateIcon()
    }

    private var previewZones: Int { max(1, pads.first?.zones ?? 2) }
    var layout: ZoneLayout { pads.first?.layout ?? .leftRight }
    /// Firmwares that need a constant stream keep the render loop running.
    private var needsStream: Bool { drivers.values.contains { ($0.keepAlive ?? 99) < 1 } }

    @objc private func onWake() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.resend() }
    }

    @objc private func onLock() {
        guard isEnabled(.lockScreen) else { return }
        engine.locked = true
        refresh()
    }

    @objc private func onUnlock() {
        guard engine.locked else { return }
        engine.locked = false
        engine.playRollCall()
        resend()
    }

    // MARK: Rendering

    private func signalsChanged() {
        let list = engine.active
        if list.map(\.id) != activeSignals.map(\.id) || list.map(\.title) != activeSignals.map(\.title) {
            activeSignals = list
            updateIcon()
        }
        refresh()
    }

    private func refresh() {
        let animating = (isOn && effect != .solid) || engine.isAnimating || timerEnd != nil || needsStream
        if animating && renderTimer == nil {
            let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.render() }
            RunLoop.main.add(t, forMode: .common)
            renderTimer = t
        } else if !animating {
            renderTimer?.invalidate()
            renderTimer = nil
        }
        render()
    }

    private func resend() { lastSent = [:]; render() }

    private func pulse(_ t: Double, _ period: Double) -> Double { 0.5 - 0.5 * cos(2 * .pi * t / period) }

    /// Ambient frame for a pad with `n` zones.
    private func ambient(_ n: Int, _ now: Date) -> [RGB] {
        guard isOn else { return Array(repeating: .off, count: n) }
        let t = now.timeIntervalSince(epoch)
        let period = 4.0 / speed
        let b = brightness
        switch effect {
        case .solid:
            return [RGB].split(zone1, zone2, zones: n).map { $0.scaled(b) }
        case .breathing:
            let k = b * (0.08 + 0.92 * pulse(t, period))
            return [RGB].split(zone1, zone2, zones: n).map { $0.scaled(k) }
        case .rainbow:
            return Array(repeating: RGB.hue(t / period * 360).scaled(b), count: n)
        case .wave:
            let step = n == 2 ? 120.0 : 360.0 / Double(max(n, 1))
            return (0..<n).map { RGB.hue(t / period * 360 + Double($0) * step).scaled(b) }
        }
    }

    private func render() {
        let now = Date()
        // Preview first (it also lets the engine retire finished signals).
        let preview = engine.compose(ambient: ambient(previewZones, now), at: now)
        if panel?.isVisible == true, frame.zones != preview { frame.zones = preview }

        for (k, d) in drivers {
            let f = d.spec.zones == previewZones ? preview : engine.compose(ambient: ambient(d.spec.zones, now), at: now)
            if lastSent[k] == f, let at = lastSentAt[k], now.timeIntervalSince(at) < (d.keepAlive ?? .infinity) { continue }
            do { try d.set(f); lastSent[k] = f; lastSentAt[k] = now } catch { lastSent[k] = nil }
        }

        // Menu bar glyph breathes while an interrupt is playing.
        if let s = activeSignals.first, s.layer == .interrupt {
            statusItem?.button?.alphaValue = 0.35 + 0.65 * pulse(now.timeIntervalSince(s.start), 1.2)
        } else if statusItem?.button?.alphaValue != 1 {
            statusItem?.button?.alphaValue = 1
        }
        if activeSignals.count != engine.active.count { activeSignals = engine.active }
        // Stop the loop once nothing is moving any more.
        if renderTimer != nil && !((isOn && effect != .solid) || engine.isAnimating || timerEnd != nil || needsStream) {
            renderTimer?.invalidate(); renderTimer = nil
        }
    }

    // MARK: Polling integrations (2 s, only when something needs it)

    private var needsPolling: Bool {
        drivers.values.contains(where: { $0.keepAlive != nil }) || !enabled.isDisjoint(with: [.slack, .teams, .chatgpt, .messages, .mail, .discord, .whatsapp, .telegram,
                                   .otherApps, .onAir, .calendar, .battery])
    }

    private func integrationsChanged() {
        guard ready else { return }
        if needsPolling && pollTimer == nil {
            let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.poll() }
            RunLoop.main.add(t, forMode: .common)
            pollTimer = t
            poll()
        } else if !needsPolling {
            pollTimer?.invalidate(); pollTimer = nil
        }
        isEnabled(.localAPI) ? server.start() : server.stop()
        // Clear signals for anything that was just switched off.
        if !isEnabled(.onAir) { engine.clear("onair") }
        if !isEnabled(.calendar) { engine.clear(prefix: "meeting") }
        if !isEnabled(.battery) { engine.clear("battery") }
        if !isEnabled(.claude) { engine.clear(prefix: "claude.") }
        if !isEnabled(.codex) { engine.clear(prefix: "codex.") }
    }

    private func poll() {
        pollTick += 1
        if drivers.values.contains(where: { $0.keepAlive != nil }) { render() }
        updateTimer()
        pollBadges()
        pollOnAir()
        if pollTick % 8 == 1 { pollCalendar() }
        if pollTick % 30 == 1 { pollBattery() }
    }

    private func pollBadges() {
        let chat = Integration.all.filter { $0.needs == .accessibility && $0.bundleID != nil && isEnabled($0.id) }
        let others = isEnabled(.otherApps)
        guard !chat.isEmpty || others else { engine.clear(prefix: "app."); return }
        let counts = badges.read()
        if badgeTrusted != DockBadgeReader.trusted { badgeTrusted = DockBadgeReader.trusted }
        let known = Set(Integration.all.compactMap(\.bundleID))
        var targets: [(bid: String, name: String, color: RGB, id: IntegrationID?)] =
            chat.map { ($0.bundleID!, $0.name, $0.color, $0.id) }
        if others {
            for (bid, v) in counts where !known.contains(bid) {
                let color = iconColors[bid] ?? DockBadgeReader.iconColor(v.url)
                iconColors[bid] = color
                let name = FileManager.default.displayName(atPath: v.url.path).replacingOccurrences(of: ".app", with: "")
                targets.append((bid, name, color, nil))
            }
        }
        var seen = Set<String>()
        for t in targets {
            seen.insert(t.bid)
            let count = counts[t.bid]?.count ?? 0
            let prev = lastBadge[t.bid] ?? 0
            lastBadge[t.bid] = count
            // Teams goes quiet during calls: you're already in the meeting.
            if count == 0 || (t.id == .teams && engine.isOnAir) {
                engine.clear("app.\(t.bid)"); continue
            }
            let level = 0.35 + 0.65 * Double(min(count, 10)) / 10
            engine.post(Signal(id: "app.\(t.bid)", title: "\(t.name) · \(count) unread", color: t.color, pattern: .solid,
                               layer: .glance, priority: Priority.chat, side: .right, level: level))
            if count > prev {
                // ChatGPT only pings when it's not the app you're looking at.
                let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
                if t.id == .chatgpt && front == t.bid { continue }
                engine.post(Signal(id: "app.\(t.bid).ripple", title: "\(t.name)", color: t.color, pattern: .pulse(1),
                                   layer: .interrupt, priority: Priority.chatRipple, ttl: 0.8))
            }
        }
        for (bid, _) in lastBadge where !seen.contains(bid) { engine.clear("app.\(bid)"); lastBadge[bid] = 0 }
    }

    private func pollOnAir() {
        guard isEnabled(.onAir) else { return }
        let live = OnAirDetector.cameraInUse() || (includeMic && OnAirDetector.micInUse())
        if live && !wasOnAir {
            engine.post(Signal(id: "onair", title: "On Air", color: Integration.get(.onAir).color, pattern: .solid,
                               layer: .glance, priority: Priority.onAir, side: .allButSliver))
        } else if !live && wasOnAir {
            engine.clear("onair")
            // Digest of what arrived during the call.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in self?.engine.playRollCall() }
        }
        wasOnAir = live
    }

    private func pollCalendar() {
        guard isEnabled(.calendar), MeetingWatcher.authorized else { engine.clear("meeting"); return }
        guard let e = meetings.nextCall(within: 300) else { engine.clear("meeting"); return }
        let left = e.startDate.timeIntervalSinceNow
        if meetings.shouldFireStart(e) {
            engine.clear("meeting")
            engine.post(Signal(id: "meeting.start", title: e.title ?? "Meeting", color: RGB(r: 255, g: 255, b: 255),
                               pattern: .pulse(2), layer: .interrupt, priority: Priority.meeting))
        } else if left > 0 {
            let mins = Int((left / 60).rounded(.up))
            engine.post(Signal(id: "meeting", title: "\(e.title ?? "Meeting") in \(mins) min", color: RGB(r: 255, g: 255, b: 255),
                               pattern: .fill(1 - left / 300), layer: .glance, priority: Priority.meeting, side: .allButSliver))
        }
    }

    private func pollBattery() {
        guard isEnabled(.battery), let (pct, onBattery) = Battery.state() else { return }
        if pct <= 10 && onBattery {
            engine.post(Signal(id: "battery", title: "Battery \(pct)%", color: Integration.get(.battery).color,
                               pattern: .breathe, layer: .glance, priority: Priority.battery, side: .left))
        } else {
            engine.clear("battery")
        }
    }

    // MARK: Agents (Claude Code hooks, Codex notify)

    func agent(_ who: String, _ what: String) {
        let isClaude = who == "claude"
        guard isEnabled(isClaude ? .claude : .codex) else { return }
        let side: Side = isClaude ? .left : .right
        let identity = isClaude ? Integration.get(.claude).color : Integration.get(.codex).color
        let name = isClaude ? "Claude" : "Codex"
        switch what {
        case "done":
            engine.clear("\(who).think"); engine.clear("\(who).input")
            engine.post(Signal(id: "\(who).done", title: "\(name) finished",
                               color: isClaude ? RGB(r: 0, g: 255, b: 60) : identity,
                               pattern: .pulse(isClaude ? 3 : 2), layer: .interrupt, priority: Priority.agentDone, side: side))
        case "input":
            engine.clear("\(who).think")
            engine.post(Signal(id: "\(who).input", title: "\(name) needs you", color: RGB(r: 255, g: 110, b: 0),
                               pattern: .breathe, layer: .interrupt, priority: Priority.needsInput, side: side, ttl: 600))
        case "error":
            engine.clear("\(who).think")
            engine.post(Signal(id: "\(who).error", title: "\(name) hit an error", color: RGB(r: 255, g: 0, b: 0),
                               pattern: .flash(3), layer: .interrupt, priority: Priority.error, side: side))
        case "clear", "think":
            engine.clear("\(who).input")
            engine.post(Signal(id: "\(who).think", title: "\(name) is working", color: identity, pattern: .think,
                               layer: .glance, priority: Priority.thinking, side: side, ttl: 900))
        default: break
        }
    }

    // MARK: Commands (CLI, lyskant:// links, localhost API)

    @objc private func onSignal(_ note: Notification) {
        guard let msg = note.object as? String else { return }
        if let q = msg.firstIndex(of: "?") {
            var p: [String: String] = [:]
            URLComponents(string: "x://x/" + msg[q...])?.queryItems?.forEach { p[$0.name] = $0.value ?? "" }
            _ = command(String(msg[..<q]), p)
            return
        }
        // Short forms: "done", "claude input", "codex done", "set a b", "effect x", "flash c", "show".
        let parts = msg.split(separator: " ").map(String.init)
        guard let head = parts.first else { return }
        switch head {
        case "done", "input", "error", "clear": agent("claude", head)
        case "claude", "codex": if parts.count > 1 { agent(head, parts[1]) }
        case "show": togglePanel()
        case "set": _ = command("color", ["hex": parts.dropFirst().first ?? "", "hex2": parts.count > 2 ? parts[2] : ""])
        case "effect": _ = command("effect", ["name": parts.count > 1 ? parts[1] : ""])
        case "flash": _ = command("signal", ["name": "flash", "color": parts.count > 1 ? parts[1] : "white", "pattern": "pulse"])
        default: break
        }
    }

    @objc private func onURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let c = URLComponents(string: s), let host = c.host else { return }
        var p: [String: String] = [:]
        c.queryItems?.forEach { p[$0.name] = $0.value ?? "" }
        let pathArg = c.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !pathArg.isEmpty && p["value"] == nil { p["value"] = pathArg }
        _ = command(host, p)
    }

    private func json(_ d: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    /// One command set for every entry point. Returns JSON.
    @discardableResult
    func command(_ cmd: String, _ p: [String: String]) -> String {
        func err(_ m: String) -> String { json(["error": m]) }
        switch cmd {
        case "signal":
            guard let name = p["name"] ?? p["value"], !name.isEmpty else { return err("name is required") }
            let color = RGB(p["color"] ?? "white") ?? RGB(r: 255, g: 255, b: 255)
            let pattern = Pattern.parse(p["pattern"] ?? "pulse")
            let layer: Layer = p["layer"] == "glance" || (p["layer"] == nil && pattern == .solid) ? .glance : .interrupt
            let side: Side = ["left": .left, "right": .right][p["side"] ?? ""] ?? .all
            var ttl: TimeInterval? = p["ttl"].flatMap(Double.init)
            if ttl == 0 { ttl = nil } else if ttl == nil && pattern.duration == nil { ttl = 30 }
            engine.post(Signal(id: "api.\(name)", title: p["title"] ?? name, color: color, pattern: pattern, layer: layer,
                               priority: p["priority"].flatMap(Int.init) ?? 50, side: side, ttl: ttl))
            return json(["ok": true])
        case "clear":
            if let name = p["name"] ?? p["value"], !name.isEmpty { engine.clear("api.\(name)") } else { engine.clearAll() }
            return json(["ok": true])
        case "color", "set":
            guard let a = RGB(p["hex"] ?? p["value"] ?? "") else { return err("hex is required") }
            let b = RGB(p["hex2"] ?? "") ?? a
            batch { zone1 = a; zone2 = b; effect = .solid; isOn = true }
            return json(["ok": true])
        case "effect":
            guard let e = Effect.allCases.first(where: { $0.rawValue.lowercased() == (p["name"] ?? p["value"] ?? "").lowercased() })
            else { return err("effect must be solid, breathing, rainbow or wave") }
            batch { isOn = true; effect = e }
            return json(["ok": true])
        case "power":
            let v = (p["value"] ?? p["state"] ?? "toggle").lowercased()
            isOn = v == "toggle" ? !isOn : (v == "on" || v == "1")
            return json(["ok": true, "on": isOn])
        case "brightness":
            guard let v = Double(p["value"] ?? "") else { return err("value 0-100 is required") }
            brightness = min(max(v / 100, 0.05), 1)
            return json(["ok": true])
        case "timer", "focus":
            let v = p["minutes"] ?? p["value"] ?? "25"
            if v == "stop" { stopTimer() } else { startTimer(minutes: Double(v) ?? 25) }
            return json(["ok": true])
        case "agent":
            agent(p["who"] ?? "claude", p["event"] ?? p["value"] ?? "done")
            return json(["ok": true])
        case "show":
            switch p["value"] ?? p["page"] {
            case "signals": page = .signals
            case "pads": page = .pads
            default: page = .main
            }
            if !(panel?.isVisible ?? false) { togglePanel() }
            return json(["ok": true])
        case "state":
            return json([
                "on": isOn, "effect": effect.rawValue, "zone1": zone1.hex, "zone2": zone2.hex,
                "brightness": Int(brightness * 100),
                "pads": pads.map { ["name": $0.name, "zones": $0.zones, "support": $0.support.rawValue] },
                "signals": activeSignals.map { ["id": $0.id, "title": $0.title, "color": $0.color.hex] },
            ])
        default:
            return err("unknown command '\(cmd)'")
        }
    }

    // MARK: Menu bar glyph

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        let lit = isOn && !pads.isEmpty
        // The Lyskant mark at menu bar size: a rounded square whose unlit edge is faint and whose
        // light edge (left side, bottom-left corner, bottom) is solid when the pad is lit.
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let unlit = NSBezierPath()
            unlit.move(to: NSPoint(x: 11.5, y: 2.75))
            unlit.appendArc(withCenter: NSPoint(x: 11.5, y: 6.5), radius: 3.75, startAngle: -90, endAngle: 0)
            unlit.line(to: NSPoint(x: 15.25, y: 11.5))
            unlit.appendArc(withCenter: NSPoint(x: 11.5, y: 11.5), radius: 3.75, startAngle: 0, endAngle: 90)
            unlit.line(to: NSPoint(x: 6.5, y: 15.25))
            unlit.appendArc(withCenter: NSPoint(x: 6.5, y: 11.5), radius: 3.75, startAngle: 90, endAngle: 180)
            let edge = NSBezierPath()
            edge.move(to: NSPoint(x: 2.75, y: 9.75))
            edge.line(to: NSPoint(x: 2.75, y: 6.5))
            edge.appendArc(withCenter: NSPoint(x: 6.5, y: 6.5), radius: 3.75, startAngle: 180, endAngle: 270)
            edge.line(to: NSPoint(x: 9.75, y: 2.75))
            for path in [unlit, edge] { path.lineWidth = 1.5; path.lineCapStyle = .butt }
            NSColor.black.withAlphaComponent(0.4).setStroke()
            unlit.stroke()
            NSColor.black.withAlphaComponent(lit ? 1 : 0.4).setStroke()
            edge.stroke()
            return true
        }
        img.isTemplate = true
        button.image = img
        button.appearsDisabled = pads.isEmpty
        button.toolTip = pads.isEmpty ? "Lyskant: no supported pad connected" : "Lyskant: \(title)"
    }
}
