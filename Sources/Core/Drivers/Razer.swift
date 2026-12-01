// Razer Chroma mousepads (Firefly, Goliathus, Strider).
// Protocol reference: OpenRGB Controllers/RazerController (90-byte razer_report).
import Foundation

final class RazerMatDriver: BaseDriver {
    enum Matrix { case linear, extended }
    var matrix: Matrix { spec.productIDs.contains(0x0C00) ? .linear : .extended }
    /// Newer pads (V2 Pro, Goliathus 3XL) use transaction id 0x1F, the rest 0x3F.
    var transaction: UInt8 { spec.productIDs.contains(where: { [0x0C08, 0x0C06].contains($0) }) ? 0x1F : 0x3F }

    /// 90-byte report on the wire, sent as feature report 0 (91 bytes with the leading ID).
    /// CRC = XOR of wire bytes 2…87.
    private func report(_ cls: UInt8, _ cmd: UInt8, _ size: UInt8, _ args: [UInt8]) -> [UInt8] {
        var w = [UInt8](repeating: 0, count: 90)
        w[1] = transaction
        w[5] = size
        w[6] = cls
        w[7] = cmd
        for (i, a) in args.prefix(80).enumerated() { w[8 + i] = a }
        var crc: UInt8 = 0
        for i in 2...87 { crc ^= w[i] }
        w[88] = crc
        return [0] + w
    }

    override func setup() throws {
        // Firefly Hyperflux needs "software mode" before it accepts frames.
        if spec.productIDs.contains(0x0068) { try link.feature(report(0x00, 0x04, 0x02, [0x03, 0x00]), "Razer mode") }
    }

    override func write(_ c: [RGB]) throws {
        let n = c.count
        switch matrix {
        case .linear:
            var args: [UInt8] = [0x00, UInt8(n - 1)]
            for x in c { args += [x.r, x.g, x.b] }
            try link.feature(report(0x03, 0x0C, 0x32, args), "Razer frame")
            usleep(1000)
            try link.feature(report(0x03, 0x0A, 0x02, [0x05, 0x00]), "Razer custom mode")
        case .extended:
            var args: [UInt8] = [0x00, 0x00, 0x00, 0x00, UInt8(n - 1)]
            for x in c { args += [x.r, x.g, x.b] }
            try link.feature(report(0x0F, 0x03, UInt8(n * 3 + 5), args), "Razer frame")
            usleep(1000)
            try link.feature(report(0x0F, 0x02, 0x0C, [0x00, 0x00, 0x08]), "Razer custom mode")
        }
    }
}

enum RazerDrivers {
    private static func mat(_ model: String, _ pid: Int, _ leds: Int, _ layout: ZoneLayout = .strip) -> DeviceSpec {
        DeviceSpec(brand: "Razer", model: model, vendorID: 0x1532, productIDs: [pid], usagePage: 0x01, usage: 0x02,
                   interface: 0, zones: leds, support: .community, layout: layout, makeDriver: RazerMatDriver.make)
    }

    static let specs: [DeviceSpec] = [
        mat("Firefly", 0x0C00, 15),
        mat("Firefly V2", 0x0C04, 19),
        mat("Firefly V2 Pro", 0x0C08, 17),
        mat("Firefly Hyperflux", 0x0068, 14),
        mat("Goliathus Chroma", 0x0C01, 1, .single),
        mat("Goliathus Chroma Extended", 0x0C02, 1, .single),
        mat("Goliathus Chroma 3XL", 0x0C06, 1, .single),
        mat("Strider Chroma", 0x0C05, 19),
    ]
}
