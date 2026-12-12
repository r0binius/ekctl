import ArgumentParser
import CoreGraphics

/// A colour as typed: `#RRGGBB` or `RRGGBB`.
package struct HexColor: Equatable, ExpressibleByArgument {
    package let red, green, blue: UInt8

    package init?(argument: String) {
        let hex = argument.hasPrefix("#") ? argument.dropFirst() : Substring(argument)
        guard hex.count == 6, let v = UInt32(hex, radix: 16) else { return nil }
        red = UInt8(v >> 16 & 0xFF)
        green = UInt8(v >> 8 & 0xFF)
        blue = UInt8(v & 0xFF)
    }

    package var cgColor: CGColor {
        CGColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }

    /// `#RRGGBB` in sRGB, whatever colour space EventKit hands back.
    package static func describe(_ color: CGColor?) -> String? {
        guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let c = color?.converted(to: srgb, intent: .defaultIntent, options: nil)?.components,
              c.count >= 3 else { return nil }
        let byte = { (x: CGFloat) in Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(c[0]), byte(c[1]), byte(c[2]))
    }
}
