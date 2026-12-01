// The light language: "Ambient, Glance, Interrupt".
//  • Ambient   — your chosen colour/effect.
//  • Glance    — quiet, persistent state occupying part of the pad (a side / some zones).
//  • Interrupt — brief whole-pad (or one-side) event, then it decays.
// Colour says who, pattern says what: pulse = done, breathe = waiting on you,
// flash = error, fill = time, think = working.
import Foundation

enum Pattern: Equatable {
    case solid
    case pulse(Int)      // n soft pulses
    case breathe         // slow, until cleared
    case flash(Int)      // n hard flashes
    case think           // low, slow shimmer / sweep
    case fill(Double)    // 0…1 of the assigned zones lit

    /// Natural length of finite patterns (used as default TTL).
    var duration: TimeInterval? {
        switch self {
        case .pulse(let n): return Double(n) * 0.8
        case .flash(let n): return Double(n) * 0.5
        default: return nil
        }
    }

    static func parse(_ s: String) -> Pattern {
        switch s.lowercased() {
        case "pulse": return .pulse(2)
        case "breathe": return .breathe
        case "flash": return .flash(3)
        case "think": return .think
        default: return .solid
        }
    }
}

enum Layer { case glance, interrupt }
enum Side { case left, right, all, allButSliver }

struct Signal: Identifiable {
    let id: String             // e.g. "claude.input", "slack", "onair"
    var title: String          // shown in the panel's Now strip
    var color: RGB
    var pattern: Pattern
    var layer: Layer
    var priority: Int          // higher wins
    var side: Side = .all
    var level: Double = 1      // brightness multiplier (e.g. unread count)
    var ttl: TimeInterval? = nil
    var start = Date()
    var ended: Date? = nil

    var expires: Date? { (ttl ?? pattern.duration).map { start.addingTimeInterval($0) } }
}

/// Priorities (higher wins).
enum Priority {
    static let error = 100, onAir = 90, needsInput = 80, meeting = 70, agentDone = 60
    static let chatRipple = 55, chat = 40, timer = 30, battery = 20, thinking = 10
}

final class SignalEngine {
    private(set) var signals: [String: Signal] = [:]
    var quietHours = false
    var locked = false
    var onChange: (() -> Void)?
    private var rollCall: (start: Date, colors: [RGB])?

    static let fadeIn = 0.15, fadeOut = 0.6

    // MARK: Posting

    func post(_ s: Signal) {
        var s = s
        if let old = signals[s.id], old.ended == nil, old.pattern == s.pattern, s.layer == .glance {
            s.start = old.start   // keep glances' phase stable when only level/colour changes
        }
        // Calls hold chat noise: chat interrupts become glances.
        if isOnAir && s.priority < Priority.onAir && s.layer == .interrupt && s.id.hasPrefix("app.") {
            s.layer = .glance; s.pattern = .solid
        }
        if quietHours && s.layer == .interrupt && s.priority < Priority.error {
            s.layer = .glance; s.pattern = .solid; s.level *= 0.6
        }
        signals[s.id] = s
        onChange?()
    }

    func clear(_ id: String) {
        guard var s = signals[id], s.ended == nil else { return }
        s.ended = Date()
        signals[id] = s
        onChange?()
    }

    func clear(prefix: String) { for k in signals.keys where k.hasPrefix(prefix) { clear(k) } }

    func clearAll() { for k in signals.keys { clear(k) } }

    var isOnAir: Bool { signals["onair"].map { $0.ended == nil } ?? false }

    /// Live, not-ending signals for the UI, most important first.
    var active: [Signal] {
        signals.values.filter { $0.ended == nil }.sorted { $0.priority > $1.priority }
    }

    /// True while something on the pad is moving. Static glances (On Air, unread counts, a
    /// meeting fill between polls) don't need the 30 fps loop once they've faded in.
    var isAnimating: Bool {
        if rollCall != nil { return true }
        let now = Date()
        return signals.values.contains { s in
            if s.ended != nil || s.expires != nil { return true }
            if now.timeIntervalSince(s.start) < Self.fadeIn + 0.1 { return true }
            switch s.pattern {
            case .solid, .fill: return false
            default: return true
            }
        }
    }

    /// Replay every waiting glance as a quick colour roll-call (used on unlock).
    func playRollCall() {
        let colors = active.filter { $0.layer == .glance && $0.id != "onair" }.map(\.color)
        guard !colors.isEmpty else { return }
        rollCall = (Date(), Array(colors.prefix(6)))
        onChange?()
    }

    // MARK: Compositing

    private func pulse(_ t: Double, _ period: Double) -> Double { 0.5 - 0.5 * cos(2 * .pi * t / period) }

    private func intensity(_ s: Signal, at now: Date) -> Double {
        let t = now.timeIntervalSince(s.start)
        switch s.pattern {
        case .solid, .fill: return 1
        case .pulse: return pulse(t, 0.8)
        case .breathe: return 0.15 + 0.85 * pulse(t, 1.6)
        case .flash: return t.truncatingRemainder(dividingBy: 0.5) < 0.25 ? 1 : 0
        case .think: return 0.25 + 0.35 * pulse(t, 2.4)
        }
    }

    /// 0…1 envelope: fade in, fade out after clear/expiry.
    private func alpha(_ s: Signal, at now: Date) -> Double {
        let up = min(1, now.timeIntervalSince(s.start) / Self.fadeIn)
        let endAt = s.ended ?? s.expires.flatMap { $0 <= now ? $0 : nil }
        guard let e = endAt else { return up }
        return up * max(0, 1 - now.timeIntervalSince(e) / Self.fadeOut)
    }

    private func zones(for side: Side, n: Int) -> [Int] {
        guard n > 1 else { return [0] }
        let half = (n + 1) / 2
        switch side {
        case .all: return Array(0..<n)
        case .left: return Array(0..<half)
        case .right: return Array(half..<n)
        case .allButSliver: return Array(1..<n)
        }
    }

    /// Compose the final frame for a pad with `n` zones over `ambient`.
    func compose(ambient: [RGB], at now: Date = Date()) -> [RGB] {
        let n = ambient.count
        var out = ambient
        if locked { return Array(repeating: .off, count: n) }

        // Drop fully faded signals.
        for (id, s) in signals where alpha(s, at: now) <= 0 && (s.ended != nil || (s.expires.map { $0 <= now } ?? false)) {
            signals[id] = nil
        }

        func blend(_ i: Int, _ c: RGB, _ a: Double) {
            let base = out[i]
            func mix(_ x: UInt8, _ y: UInt8) -> UInt8 { UInt8(max(0, min(255, Double(x) * (1 - a) + Double(y) * a))) }
            out[i] = RGB(r: mix(base.r, c.r), g: mix(base.g, c.g), b: mix(base.b, c.b))
        }

        let live = signals.values.sorted { $0.priority < $1.priority }  // low first, high paints last

        // Glances: share zones; on one-zone pads they time-slice (a short tint every 20 s).
        // During a focus timer, chat glances wait (they're replayed when the timer ends).
        let focusing = signals["timer"].map { $0.ended == nil } ?? false
        let glances = live.filter { $0.layer == .glance && !(focusing && $0.id.hasPrefix("app.")) }
        if n == 1 {
            if let g = glances.last, now.timeIntervalSince1970.truncatingRemainder(dividingBy: 20) < 1.2 {
                blend(0, g.color.scaled(g.level * intensity(g, at: now)), alpha(g, at: now))
            }
        } else {
            var bySide: [String: [Signal]] = [:]
            for g in glances { bySide["\(g.side)", default: []].append(g) }
            for (_, group) in bySide {
                // Several glances on one side: rotate every 3 s.
                let g = group.count == 1 ? group[0] : group[Int(now.timeIntervalSince1970 / 3) % group.count]
                let zs = zones(for: g.side, n: n)
                paint(g, zs, now, blend)
            }
        }

        // Interrupts: the top one per side; an `.all` interrupt covers everything.
        let interrupts = live.filter { $0.layer == .interrupt }
        if let top = interrupts.last {
            // An agent's one-sided interrupt only keeps to its side when the other side is busy
            // (Claude left, Codex right); alone, it takes the whole pad.
            let other: Side = top.side == .left ? .right : .left
            let otherBusy = live.contains { $0.side == other && $0.ended == nil }
            if top.side == .all || top.side == .allButSliver || n == 1 || !otherBusy {
                paint(top, zones(for: .all, n: n), now, blend)
            } else {
                for side in [Side.left, .right] {
                    if let s = interrupts.last(where: { $0.side == side }) { paint(s, zones(for: side, n: n), now, blend) }
                }
            }
        }

        // Roll-call: each waiting colour for 0.3 s, then crossfade home.
        if let rc = rollCall {
            let t = now.timeIntervalSince(rc.start)
            let idx = Int(t / 0.3)
            if idx < rc.colors.count {
                for i in 0..<n { blend(i, rc.colors[idx], 1) }
            } else {
                rollCall = nil
            }
        }

        if quietHours { out = out.map { $0.scaled(0.2) } }
        return out
    }

    private func paint(_ s: Signal, _ zs: [Int], _ now: Date, _ blend: (Int, RGB, Double) -> Void) {
        let a = alpha(s, at: now)
        guard a > 0 else { return }
        switch s.pattern {
        case .fill(let level):
            // Light zones in order; the last lit zone is partial.
            let lit = level * Double(zs.count)
            for (k, i) in zs.enumerated() {
                let f = min(1, max(0, lit - Double(k)))
                blend(i, s.color.scaled(s.level * max(f, 0.04)), a)
            }
        case .think where zs.count > 2:
            // A soft dot travelling along the zones.
            let t = now.timeIntervalSince(s.start)
            let pos = (t / 2.4).truncatingRemainder(dividingBy: 1) * Double(zs.count)
            for (k, i) in zs.enumerated() {
                let d = min(abs(Double(k) - pos), Double(zs.count) - abs(Double(k) - pos))
                blend(i, s.color.scaled(s.level * max(0.15, 1 - d / 2)), a)
            }
        default:
            let c = s.color.scaled(s.level * intensity(s, at: now))
            for i in zs { blend(i, c, a) }
        }
    }
}
