// Native macOS driver for the SteelSeries QcK Prism (Cloth) RGB mousepad.
// Talks to the pad's vendor HID interface directly via IOKit — no SteelSeries GG needed.
import Foundation
import IOKit.hid

/// Shared identifiers for the menu bar app and the CLI.
enum Brand {
    static let appBundleID = "com.lyskant.app"
    static let signal = Notification.Name("com.lyskant.signal")
}

struct RGB: Equatable {
    var r: UInt8, g: UInt8, b: UInt8
    init(r: UInt8, g: UInt8, b: UInt8) { self.r = r; self.g = g; self.b = b }
    init(_ r: Double, _ g: Double, _ b: Double) {
        func c(_ v: Double) -> UInt8 { UInt8(max(0, min(255, (v * 255).rounded()))) }
        self.r = c(r); self.g = c(g); self.b = c(b)
    }
    static let off = RGB(r: 0, g: 0, b: 0)

    static let names: [String: RGB] = [
        "red": RGB(r: 255, g: 0, b: 0), "green": RGB(r: 0, g: 255, b: 0), "blue": RGB(r: 0, g: 0, b: 255),
        "white": RGB(r: 255, g: 255, b: 255), "off": .off, "black": .off,
        "yellow": RGB(r: 255, g: 200, b: 0), "cyan": RGB(r: 0, g: 255, b: 255),
        "magenta": RGB(r: 255, g: 0, b: 255), "purple": RGB(r: 128, g: 0, b: 255),
        "orange": RGB(r: 255, g: 80, b: 0), "pink": RGB(r: 255, g: 40, b: 120),
    ]

    /// Accepts "ff0000", "#ff0000", "255,0,0" or a color name.
    init?(_ s: String) {
        let t = s.lowercased().trimmingCharacters(in: .whitespaces)
        if let n = RGB.names[t] { self = n; return }
        if t.contains(",") {
            let p = t.split(separator: ",").compactMap { UInt8($0.trimmingCharacters(in: .whitespaces)) }
            guard p.count == 3 else { return nil }
            self.init(r: p[0], g: p[1], b: p[2]); return
        }
        let hex = t.hasPrefix("#") ? String(t.dropFirst()) : t
        guard hex.count == 6, let v = UInt32(hex, radix: 16) else { return nil }
        self.init(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF))
    }

    var hex: String { String(format: "%02x%02x%02x", r, g, b) }

    func scaled(_ k: Double) -> RGB {
        RGB(Double(r) / 255 * k, Double(g) / 255 * k, Double(b) / 255 * k)
    }

    /// Hue in degrees, full saturation/value.
    static func hue(_ h: Double) -> RGB {
        let h = (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let x = 1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1)
        switch h {
        case ..<60: return RGB(1, x, 0)
        case ..<120: return RGB(x, 1, 0)
        case ..<180: return RGB(0, 1, x)
        case ..<240: return RGB(0, x, 1)
        case ..<300: return RGB(x, 0, 1)
        default: return RGB(1, 0, x)
        }
    }
}
