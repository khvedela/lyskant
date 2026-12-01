// SteelSeries QcK Prism family.
// Protocol reference: OpenRGB Controllers/SteelSeriesController/SteelSeriesQCKMatController.
import Foundation

final class QckPrismDriver: BaseDriver {
    /// Zone 0 = bottom edge, zone 1 = top edge. 525-byte feature report (ID 0), then 0x0D apply.
    override func write(_ c: [RGB]) throws {
        var p = Packet(525)
        p[0x01] = 0x0E
        p[0x03] = 0x02
        p.put(0x05, c[0])
        p[0x08] = 0xFF; p[0x09] = 0x32; p[0x0A] = 0xC8
        p[0x0E] = 0x01
        p.put(0x11, c[1])
        p[0x14] = 0xFF; p[0x15] = 0x32; p[0x16] = 0xC8
        p[0x19] = 0x01; p[0x1A] = 0x01; p[0x1C] = 0x01
        try link.feature(p.b, "Colour report")
        var apply = Packet(65)
        apply[0x01] = 0x0D
        try link.output(apply.b, "Apply report")
    }
}

enum SteelSeriesDrivers {
    private static func qck(_ model: String, _ pids: [Int], _ support: Support) -> DeviceSpec {
        DeviceSpec(brand: "SteelSeries", model: model, vendorID: 0x1038, productIDs: pids, usagePage: 0xFFC0,
                   zones: 2, support: support, layout: .bottomTop, makeDriver: QckPrismDriver.make)
    }

    static let specs: [DeviceSpec] = [
        qck("QcK Prism Cloth", [0x150D], .verified),
        qck("QcK Prism Cloth Medium", [0x150A], .community),
        qck("QcK Prism Cloth 3XL", [0x1516], .community),
        qck("QcK Prism Cloth 4XL", [0x1518], .community),
        qck("QcK Prism Cloth 5XL", [0x151A], .community),
        qck("QcK Prism XL Destiny Editions", [0x151E, 0x1520], .community),
        qck("QcK Prism XL CS:GO Editions", [0x1514, 0x151C], .community),
    ]
}
