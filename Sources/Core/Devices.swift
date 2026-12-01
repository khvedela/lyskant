// Device layer: every supported pad is a DeviceSpec (identity + zone count + driver factory).
// Drivers talk raw HID through HIDLink. Protocols are re-implemented from public documentation
// in the OpenRGB project (no vendor code is used).
import Foundation
import IOKit.hid

/// How confident we are that a model works.
enum Support: String {
    case verified = "Verified"      // tested on real hardware with Lyskant
    case community = "Untested"     // protocol from OpenRGB, not yet tested with Lyskant
}

/// How zones sit on the physical pad (drives the preview and the "side" wording).
enum ZoneLayout {
    case leftRight      // zone 1 left, zone 2 right
    case bottomTop      // zone 1 bottom edge, zone 2 top edge
    case strip          // many LEDs in a run; first half / second half
    case single         // one zone for the whole pad

    var names: (String, String) {
        switch self {
        case .leftRight: return ("left", "right")
        case .bottomTop: return ("bottom", "top")
        case .strip, .single: return ("first half", "second half")
        }
    }
}

struct DeviceSpec {
    let brand: String
    let model: String
    let vendorID: Int
    let productIDs: [Int]
    /// Narrow the match to the lighting interface. nil = don't filter on that key.
    var usagePage: Int? = nil
    var usage: Int? = nil
    var interface: Int? = nil
    let zones: Int
    let support: Support
    var layout: ZoneLayout = .strip
    let makeDriver: (HIDLink, DeviceSpec) -> LightingDriver

    var name: String { "\(brand) \(model)" }

    var matching: [[String: Any]] {
        productIDs.map { pid in
            var d: [String: Any] = [kIOHIDVendorIDKey: vendorID, kIOHIDProductIDKey: pid]
            if let usagePage { d[kIOHIDPrimaryUsagePageKey] = usagePage }
            if let usage { d[kIOHIDPrimaryUsageKey] = usage }
            return d
        }
    }

    func matches(_ device: IOHIDDevice) -> Bool {
        func int(_ k: String) -> Int? { IOHIDDeviceGetProperty(device, k as CFString) as? Int }
        guard int(kIOHIDVendorIDKey) == vendorID, let pid = int(kIOHIDProductIDKey), productIDs.contains(pid) else { return false }
        if let usagePage, int(kIOHIDPrimaryUsagePageKey) != usagePage { return false }
        if let usage, int(kIOHIDPrimaryUsageKey) != usage { return false }
        if let interface {
            // macOS exposes the USB interface number on the HID service's parent; it is not
            // always present, so only reject when it is present and different.
            if let n = IOHIDDeviceGetProperty(device, "bInterfaceNumber" as CFString) as? Int, n != interface { return false }
        }
        return true
    }
}

protocol LightingDriver: AnyObject {
    var spec: DeviceSpec { get }
    var link: HIDLink { get }
    /// One colour per zone, `spec.zones` long.
    func set(_ colors: [RGB]) throws
    /// Some firmwares fall back to their own animation unless the frame is re-sent this often.
    var keepAlive: TimeInterval? { get }
}

extension LightingDriver {
    var keepAlive: TimeInterval? { nil }
}

/// Base class for simple drivers: holds spec + link and runs a one-time `setup()` before the first frame.
class BaseDriver: LightingDriver {
    let spec: DeviceSpec
    let link: HIDLink
    private var didSetup = false
    var keepAlive: TimeInterval? { nil }
    required init(link: HIDLink, spec: DeviceSpec) { self.link = link; self.spec = spec }
    func setup() throws {}
    func write(_ colors: [RGB]) throws {}
    final func set(_ colors: [RGB]) throws {
        if !didSetup { try setup(); didSetup = true }
        var c = colors
        if c.count < spec.zones { c += Array(repeating: c.last ?? .off, count: spec.zones - c.count) }
        try write(Array(c.prefix(spec.zones)))
    }
    static func make(_ link: HIDLink, _ spec: DeviceSpec) -> LightingDriver { Self(link: link, spec: spec) }
}

enum HIDError: Error, CustomStringConvertible {
    case openFailed(IOReturn), sendFailed(String, IOReturn)
    var description: String {
        switch self {
        case .openFailed(let r): return String(format: "Could not open device (IOReturn 0x%08x)", r)
        case .sendFailed(let w, let r): return String(format: "%@ failed (IOReturn 0x%08x)", w, r)
        }
    }
}

/// Thin wrapper over an opened IOHIDDevice.
final class HIDLink {
    let device: IOHIDDevice
    init(_ device: IOHIDDevice) throws {
        self.device = device
        let r = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard r == kIOReturnSuccess else { throw HIDError.openFailed(r) }
    }
    deinit { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }

    /// `bytes` follows hidapi convention: bytes[0] is the report ID (0 = unnumbered).
    private func send(_ type: IOHIDReportType, _ bytes: [UInt8], _ what: String) throws {
        let id = bytes[0]
        let r: IOReturn = bytes.withUnsafeBufferPointer { buf in
            // Unnumbered reports go on the wire without the leading 0.
            id == 0
                ? IOHIDDeviceSetReport(device, type, 0, buf.baseAddress! + 1, bytes.count - 1)
                : IOHIDDeviceSetReport(device, type, CFIndex(id), buf.baseAddress!, bytes.count)
        }
        guard r == kIOReturnSuccess else { throw HIDError.sendFailed(what, r) }
    }
    func feature(_ bytes: [UInt8], _ what: String = "Feature report") throws { try send(kIOHIDReportTypeFeature, bytes, what) }
    func output(_ bytes: [UInt8], _ what: String = "Output report") throws { try send(kIOHIDReportTypeOutput, bytes, what) }

    func getFeature(id: UInt8, length: Int) -> [UInt8]? {
        var buf = [UInt8](repeating: 0, count: length)
        var len = CFIndex(length)
        let r = IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, CFIndex(id), &buf, &len)
        return r == kIOReturnSuccess ? Array(buf.prefix(len)) : nil
    }

    var productName: String? { IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String }
}

/// Little helper for building fixed-size packets.
struct Packet {
    var b: [UInt8]
    init(_ size: Int) { b = [UInt8](repeating: 0, count: size) }
    subscript(i: Int) -> UInt8 { get { b[i] } set { b[i] = newValue } }
    mutating func put(_ i: Int, _ c: RGB) { b[i] = c.r; b[i + 1] = c.g; b[i + 2] = c.b }
}

// MARK: - Registry

enum DeviceRegistry {
    /// Every model Lyskant knows. Order matters only for display.
    static var all: [DeviceSpec] =
        SteelSeriesDrivers.specs + RazerDrivers.specs + CorsairDrivers.specs + OtherDrivers.specs

    static func spec(for device: IOHIDDevice) -> DeviceSpec? { all.first { $0.matches(device) } }

    static var matchingDictionaries: CFArray { all.flatMap(\.matching) as CFArray }

    static func driver(for device: IOHIDDevice) -> LightingDriver? {
        guard let spec = spec(for: device), let link = try? HIDLink(device) else { return nil }
        return spec.makeDriver(link, spec)
    }

    /// For the CLI: open every connected supported pad once.
    static func connectedDrivers() -> [LightingDriver] {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatchingMultiple(m, matchingDictionaries)
        IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        let devices = (IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice>) ?? []
        var seen = Set<String>(), out: [LightingDriver] = []
        for d in devices {
            // One driver per physical device even if several interfaces match.
            let key = "\((IOHIDDeviceGetProperty(d, kIOHIDLocationIDKey as CFString) as? Int) ?? 0)"
            guard !seen.contains(key), let drv = driver(for: d) else { continue }
            seen.insert(key); out.append(drv)
        }
        return out
    }
}

// MARK: - Zone mapping

extension Array where Element == RGB {
    /// Spread a two-colour (left/right) design across `n` zones: first half A, second half B.
    static func split(_ a: RGB, _ b: RGB, zones n: Int) -> [RGB] {
        guard n > 1 else { return [a] }
        return (0..<n).map { $0 < (n + 1) / 2 ? a : b }
    }
}
