// HyperX, ASUS ROG, Cooler Master, Roccat, AOC and Holtek mousepads.
// Protocol references: the matching controllers in OpenRGB's Controllers/ directory.
import Foundation

/// HyperX Fury Ultra / Pulsefire Mat (20 LEDs) and Pulsefire Mat XL (2 LEDs).
/// Header feature report, then two 16-LED blocks of [0x81 R G B]. Firmware needs a steady stream.
final class HyperXMatDriver: BaseDriver {
    override var keepAlive: TimeInterval? { 0.05 }
    override func write(_ c: [RGB]) throws {
        var head = Packet(65)
        head[1] = 0x04; head[2] = 0xF2; head[9] = 0x02
        try link.feature(head.b, "HyperX header")
        for block in 0..<2 {
            var p = Packet(65)
            for i in 0..<16 {
                let idx = block * 16 + i
                let x = idx < c.count ? c[idx] : .off
                p[1 + 4 * i] = 0x81
                p.put(2 + 4 * i, x)
            }
            try link.feature(p.b, "HyperX colours")
        }
    }
}

/// ASUS ROG Balteus / Balteus Qi: 15 LEDs, output report ID 0xEE.
final class AsusBalteusDriver: BaseDriver {
    override func write(_ c: [RGB]) throws {
        var p = Packet(65)
        p[0] = 0xEE; p[1] = 0xC0; p[2] = 0x81
        for (i, x) in c.prefix(15).enumerated() { p.put(5 + 4 * i + 1, x) }
        try link.output(p.b, "ASUS direct")
    }
}

/// Cooler Master MP750: a single colour, static mode.
final class CoolerMasterMP750Driver: BaseDriver {
    override func write(_ c: [RGB]) throws {
        var p = Packet(65)
        p[1] = 0x01; p[2] = 0x04
        p.put(3, c[0])
        p[6] = 0x80
        try link.output(p.b, "Cooler Master colour")
    }
}

/// Roccat Sense AIMO: left/right LEDs. Switch to direct mode once, then feature report 0x03.
final class RoccatAimoDriver: BaseDriver {
    override func setup() throws {
        let profile = link.getFeature(id: 0x02, length: 19).flatMap { $0.count > 1 ? $0[1] : nil } ?? 0x00
        var p = Packet(19)
        p[0] = 0x02; p[1] = profile
        for base in [2, 10] {
            p[base] = 0x0B; p[base + 1] = 0x80; p[base + 2] = 0xFF
            p[base + 7] = 0xFF
        }
        try link.feature(p.b, "Roccat direct mode")
    }
    override func write(_ c: [RGB]) throws {
        var p = Packet(9)
        p[0] = 0x03
        p.put(1, c[0]); p[4] = 0xFF
        p.put(5, c[1]); p[8] = 0xFF
        try link.feature(p.b, "Roccat colours")
    }
}

/// AOC AGON AMM700: one colour, 32-byte feature report ID 0x20.
final class AocAgonDriver: BaseDriver {
    override func write(_ c: [RGB]) throws {
        var p = Packet(32)
        p[0] = 0x20
        p[1] = 0x03; p[2] = 0x02; p[3] = 0x00; p[4] = 0x01; p[5] = 0x00
        p.put(6, c[0])
        for i in [0x09, 0x0C, 0x0F, 0x10, 0x13, 0x17, 0x19, 0x1A, 0x1B, 0x1D] { p[i] = 0xFF }
        p[0x0D] = 0x3F; p[0x1E] = 0x32; p[0x1F] = 0x32
        try link.feature(p.b, "AOC colour")
    }
}

/// Holtek A1FA generic mousemat: one colour, 9-byte feature report.
final class HoltekMatDriver: BaseDriver {
    override func write(_ c: [RGB]) throws {
        var p = Packet(9)
        p[1] = 0x08; p[2] = 0x00; p[3] = 0x20; p[4] = 0x00; p[5] = 0x00
        p.put(6, c[0])
        try link.feature(p.b, "Holtek colour")
    }
}

enum OtherDrivers {
    static let specs: [DeviceSpec] = [
        DeviceSpec(brand: "HyperX", model: "Fury Ultra", vendorID: 0x0951, productIDs: [0x1705], interface: 0,
                   zones: 20, support: .community, layout: .strip, makeDriver: HyperXMatDriver.make),
        DeviceSpec(brand: "HyperX", model: "Pulsefire Mat", vendorID: 0x03F0, productIDs: [0x0F8D], usagePage: 0xFF90,
                   usage: 0xFF00, zones: 20, support: .community, layout: .strip, makeDriver: HyperXMatDriver.make),
        DeviceSpec(brand: "HyperX", model: "Pulsefire Mat RGB XL", vendorID: 0x0951, productIDs: [0x1741], usagePage: 0x0C,
                   usage: 0x01, zones: 2, support: .community, layout: .leftRight, makeDriver: HyperXMatDriver.make),
        DeviceSpec(brand: "ASUS ROG", model: "Balteus", vendorID: 0x0B05, productIDs: [0x1891], usagePage: 0xFF06,
                   usage: 0x01, zones: 15, support: .community, layout: .strip, makeDriver: AsusBalteusDriver.make),
        DeviceSpec(brand: "ASUS ROG", model: "Balteus Qi", vendorID: 0x0B05, productIDs: [0x1890], usagePage: 0xFF06,
                   usage: 0x01, zones: 15, support: .community, layout: .strip, makeDriver: AsusBalteusDriver.make),
        DeviceSpec(brand: "Cooler Master", model: "MP750 (M / L / XL)", vendorID: 0x2516, productIDs: [0x0105, 0x0107, 0x0109],
                   usagePage: 0xFF00, usage: 0x01, zones: 1, support: .community, layout: .single,
                   makeDriver: CoolerMasterMP750Driver.make),
        DeviceSpec(brand: "Roccat", model: "Sense AIMO (Mid / XXL)", vendorID: 0x1E7D, productIDs: [0x343A, 0x343B],
                   usagePage: 0xFF01, usage: 0x01, interface: 0, zones: 2, support: .community, layout: .leftRight,
                   makeDriver: RoccatAimoDriver.make),
        DeviceSpec(brand: "AOC", model: "AGON AMM700", vendorID: 0x3938, productIDs: [0x1162], usagePage: 0xFF19,
                   usage: 0xFF19, interface: 1, zones: 1, support: .community, layout: .single, makeDriver: AocAgonDriver.make),
        DeviceSpec(brand: "Holtek", model: "A1FA RGB mousemat (generic brands)", vendorID: 0x04D9, productIDs: [0xA1FA],
                   interface: 2, zones: 1, support: .community, layout: .single, makeDriver: HoltekMatDriver.make),
    ]
}
