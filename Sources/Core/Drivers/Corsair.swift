// Corsair MM700 (V2 protocol) and MM800 Polaris (V1 protocol).
// Protocol reference: OpenRGB Controllers/CorsairPeripheralV2Controller, CorsairPeripheralController.
import Foundation

/// MM700 / MM700 3XL: 3 zones (left, right, logo), planar R…G…B colour block, software render mode.
final class CorsairV2MatDriver: BaseDriver {
    override var keepAlive: TimeInterval? { 25 }   // firmware returns to hardware mode after ~30 s idle

    private func cmd(_ bytes: [UInt8]) throws {
        var p = Packet(65)
        for (i, b) in bytes.enumerated() { p[1 + i] = b }
        try link.output(p.b, "Corsair command")
        usleep(2000)
    }

    override func setup() throws {
        try cmd([0x08, 0x0D, 0x00, 0x22])            // start transaction
        try cmd([0x08, 0x05, 0x01, 0x00])            // stop transaction
        try cmd([0x08, 0x01, 0x03, 0x00, 0x02])      // render mode: software
        try cmd([0x08, 0x02, 0x5F, 0x00])            // lighting control
    }

    override func write(_ c: [RGB]) throws {
        try cmd([0x08, 0x0D, 0x01, 0x22])
        var block: [UInt8] = [0x08, 0x06, 0x01, UInt8(c.count * 3), 0x00, 0x00, 0x00]
        block += c.map(\.r) + c.map(\.g) + c.map(\.b)
        try cmd(block)
        try cmd([0x08, 0x05, 0x01, 0x00])
    }
}

/// MM800 RGB Polaris: one run of 15 LEDs.
final class CorsairMM800Driver: BaseDriver {
    private func cmd(_ bytes: [UInt8]) throws {
        var p = Packet(65)
        for (i, b) in bytes.enumerated() { p[1 + i] = b }
        try link.output(p.b, "Corsair command")
    }

    override func setup() throws {
        try cmd([0x07, 0x04, 0x02])                  // special function control
        try cmd([0x07, 0x05, 0x02, 0x00, 0x04])      // lighting control: mousemat
    }

    override func write(_ c: [RGB]) throws {
        var bytes: [UInt8] = [0x07, 0x22, 0x0F, 0x00]
        for x in c { bytes += [x.r, x.g, x.b] }
        try cmd(bytes)
    }
}

enum CorsairDrivers {
    static let specs: [DeviceSpec] = [
        DeviceSpec(brand: "Corsair", model: "MM700 RGB", vendorID: 0x1B1C, productIDs: [0x1B9B], usagePage: 0xFF42,
                   interface: 1, zones: 3, support: .community, layout: .strip, makeDriver: CorsairV2MatDriver.make),
        DeviceSpec(brand: "Corsair", model: "MM700 RGB 3XL", vendorID: 0x1B1C, productIDs: [0x1BC9], usagePage: 0xFF42,
                   interface: 1, zones: 3, support: .community, layout: .strip, makeDriver: CorsairV2MatDriver.make),
        DeviceSpec(brand: "Corsair", model: "MM800 RGB Polaris", vendorID: 0x1B1C, productIDs: [0x1B3B], usagePage: 0xFFC2,
                   zones: 15, support: .community, layout: .strip, makeDriver: CorsairMM800Driver.make),
    ]
}
