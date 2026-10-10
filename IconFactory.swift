import AppKit
import CoreGraphics
import Foundation

// Icone originali HalleyMac, generate offline durante la compilazione.
// Nessuna dipendenza esterna o immagine proprietaria.
@main
enum HalleyIconFactory {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            throw NSError(domain: "HalleyIconFactory", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Specificare la cartella Resources"])
        }
        let resources = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        let iconset = resources.appendingPathComponent("AppIcon.iconset", isDirectory: true)
        try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

        for side in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
                try render(size: side * scale, menu: false)
                    .write(to: iconset.appendingPathComponent(name), options: .atomic)
            }
        }
        try render(size: 256, menu: false)
            .write(to: resources.appendingPathComponent("AppIconPreview.png"), options: .atomic)
        for side in [22, 44, 256] {
            let name = side == 22 ? "MenuBarTemplate.png" :
                       (side == 44 ? "MenuBarTemplate@2x.png" : "MenuBarTemplate_256.png")
            try render(size: side, menu: true)
                .write(to: resources.appendingPathComponent(name), options: .atomic)
        }
        let iconutil = Process()
        iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        iconutil.arguments = ["-c", "icns", "-o",
                              resources.appendingPathComponent("AppIcon.icns").path,
                              iconset.path]
        try iconutil.run()
        iconutil.waitUntilExit()
        guard iconutil.terminationStatus == 0 else {
            throw NSError(domain: "HalleyIconFactory", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "iconutil non ha creato AppIcon.icns"])
        }
        try FileManager.default.removeItem(at: iconset)
        print("Risorse create: AppIcon.icns, AppIconPreview.png, MenuBarTemplate.png")
    }

    private static func render(size: Int, menu: Bool) throws -> Data {
        guard let image = NSBitmapImageRep(bitmapDataPlanes: nil,
                                         pixelsWide: size, pixelsHigh: size,
                                         bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0),
              let graphics = NSGraphicsContext(bitmapImageRep: image) else {
            throw NSError(domain: "HalleyIconFactory", code: 3)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        graphics.imageInterpolation = .high
        let c = graphics.cgContext
        let design: CGFloat = menu ? 100 : 1024
        c.scaleBy(x: CGFloat(size) / design, y: CGFloat(size) / design)
        // Sfondo veramente trasparente nella variante template della barra menu.
        c.clear(CGRect(x: 0, y: 0, width: design, height: design))
        c.setAllowsAntialiasing(true)
        c.setShouldAntialias(true)
        if menu { drawMenu(in: c) } else { drawApp(in: c) }
        c.flush()
        NSGraphicsContext.restoreGraphicsState()
        guard let data = image.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "HalleyIconFactory", code: 4)
        }
        return data
    }

    private static func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat,
                              _ alpha: CGFloat = 1) -> CGColor {
        NSColor(calibratedRed: r / 255, green: g / 255, blue: b / 255,
                alpha: alpha).cgColor
    }

    private static func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                   colors: colors as CFArray, locations: locations)!
    }

    private static func drawApp(in c: CGContext) {
        let bounds = CGRect(x: 16, y: 16, width: 992, height: 992)
        let shape = CGPath(roundedRect: bounds, cornerWidth: 210, cornerHeight: 210, transform: nil)
        c.saveGState()
        c.addPath(shape)
        c.clip()
        c.drawLinearGradient(
            gradient([color(6, 104, 226), color(11, 32, 126), color(42, 15, 116)],
                     [0, 0.53, 1]),
            start: CGPoint(x: 40, y: 980), end: CGPoint(x: 910, y: 85), options: [])
        // Nebulosa viola, tenue e senza particelle decorative.
        c.drawRadialGradient(
            gradient([color(164, 45, 245, 0.61), color(113, 45, 236, 0.22),
                      color(82, 25, 196, 0)], [0, 0.48, 1]),
            startCenter: CGPoint(x: 890, y: 95), startRadius: 40,
            endCenter: CGPoint(x: 820, y: 140), endRadius: 620,
            options: [.drawsAfterEndLocation])
        c.drawRadialGradient(
            gradient([color(38, 206, 255, 0.47), color(48, 143, 253, 0)], [0, 1]),
            startCenter: CGPoint(x: 110, y: 930), startRadius: 0,
            endCenter: CGPoint(x: 210, y: 830), endRadius: 560, options: [])
        // Arco astratto che richiama una nebulosa, senza appesantire il glifo.
        c.saveGState()
        c.addEllipse(in: CGRect(x: 140, y: -490, width: 1320, height: 1000))
        c.setStrokeColor(color(120, 111, 255, 0.14))
        c.setLineWidth(130)
        c.strokePath()
        c.restoreGState()
        // Scia secondaria viola.
        let violet = CGMutablePath()
        violet.move(to: CGPoint(x: 247, y: 307))
        violet.addCurve(to: CGPoint(x: 884, y: 776),
                        control1: CGPoint(x: 400, y: 540),
                        control2: CGPoint(x: 701, y: 697))
        violet.addCurve(to: CGPoint(x: 370, y: 252),
                        control1: CGPoint(x: 665, y: 613),
                        control2: CGPoint(x: 491, y: 382))
        violet.closeSubpath()
        c.saveGState()
        c.addPath(violet)
        c.clip()
        c.drawLinearGradient(
            gradient([color(238, 214, 255), color(164, 103, 251), color(118, 61, 232, 0.88)],
                     [0, 0.52, 1]),
            start: CGPoint(x: 300, y: 330), end: CGPoint(x: 765, y: 795), options: [])
        c.restoreGState()
        // Scia primaria ciano: due forme nette e geometriche.
        let cyan = CGMutablePath()
        cyan.move(to: CGPoint(x: 242, y: 315))
        cyan.addCurve(to: CGPoint(x: 906, y: 863),
                      control1: CGPoint(x: 377, y: 604),
                      control2: CGPoint(x: 688, y: 785))
        cyan.addCurve(to: CGPoint(x: 350, y: 366),
                      control1: CGPoint(x: 695, y: 723),
                      control2: CGPoint(x: 509, y: 552))
        cyan.closeSubpath()
        c.saveGState()
        c.addPath(cyan)
        c.clip()
        c.drawLinearGradient(
            gradient([color(245, 253, 255), color(145, 231, 255), color(37, 154, 255)],
                     [0, 0.45, 1]),
            start: CGPoint(x: 295, y: 350), end: CGPoint(x: 830, y: 820), options: [])
        c.restoreGState()
        // Nucleo bianco con alone leggero.
        c.drawRadialGradient(
            gradient([color(182, 231, 255, 0.45), color(194, 178, 255, 0)], [0, 1]),
            startCenter: CGPoint(x: 296, y: 294), startRadius: 40,
            endCenter: CGPoint(x: 296, y: 294), endRadius: 183,
            options: [])
        c.setFillColor(color(249, 250, 255))
        c.fillEllipse(in: CGRect(x: 213, y: 210, width: 168, height: 168))
        c.restoreGState()
        c.addPath(shape)
        c.setStrokeColor(color(215, 235, 255, 0.20))
        c.setLineWidth(5)
        c.strokePath()
    }

    private static func drawMenu(in c: CGContext) {
        c.setFillColor(color(0, 0, 0))
        let upper = CGMutablePath()
        upper.move(to: CGPoint(x: 20, y: 27))
        upper.addCurve(to: CGPoint(x: 91, y: 91),
                       control1: CGPoint(x: 41, y: 59),
                       control2: CGPoint(x: 71, y: 82))
        upper.addCurve(to: CGPoint(x: 28, y: 43),
                       control1: CGPoint(x: 66, y: 77),
                       control2: CGPoint(x: 44, y: 54))
        upper.closeSubpath()
        c.addPath(upper)
        c.fillPath()
        let lower = CGMutablePath()
        lower.move(to: CGPoint(x: 24, y: 20))
        lower.addCurve(to: CGPoint(x: 85, y: 65),
                       control1: CGPoint(x: 41, y: 40),
                       control2: CGPoint(x: 63, y: 57))
        lower.addCurve(to: CGPoint(x: 35, y: 20),
                       control1: CGPoint(x: 61, y: 45),
                       control2: CGPoint(x: 43, y: 25))
        lower.closeSubpath()
        c.addPath(lower)
        c.fillPath()
        c.fillEllipse(in: CGRect(x: 9, y: 9, width: 31, height: 31))
    }
}
