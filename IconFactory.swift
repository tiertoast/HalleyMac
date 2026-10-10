import AppKit
import CoreGraphics
import CryptoKit
import Foundation

// La sorgente dell'icona principale è l'immagine approvata, NON un ridisegno.
// La cometa della barra dei menu è invece un glifo monocromatico vettoriale.
@main
enum HalleyIconFactory {
    private static let expectedSourceSHA256 =
        "763e281d6b1bcb38a838545c60e52062abc33abf3a2f4bfd6fd77999f0946d98"

    static func main() throws {
        guard CommandLine.arguments.count == 3 else {
            throw error("Uso: halley-icons <Resources> <AppIconApproved_1024.webp>")
        }
        let resources = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let approved = try readApprovedImage(at: URL(fileURLWithPath: CommandLine.arguments[2]))
        let fm = FileManager.default
        try fm.createDirectory(at: resources, withIntermediateDirectories: true)
        let iconset = resources.appendingPathComponent("AppIcon.iconset", isDirectory: true)
        try fm.createDirectory(at: iconset, withIntermediateDirectories: true)

        for side in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
                try render(size: side * scale, approved: approved, template: false)
                    .write(to: iconset.appendingPathComponent(name), options: .atomic)
            }
        }
        try render(size: 1024, approved: approved, template: false)
            .write(to: resources.appendingPathComponent("AppIconPreview.png"), options: .atomic)

        // Una versione 256 px, ridimensionata da macOS a 18 pt:
        // evita di mostrare un PNG 22 px ingrandito sui monitor Retina.
        for side in [22, 44, 256] {
            let name = side == 22 ? "MenuBarTemplate.png" :
                (side == 44 ? "MenuBarTemplate@2x.png" : "MenuBarTemplate_256.png")
            try render(size: side, approved: nil, template: true)
                .write(to: resources.appendingPathComponent(name), options: .atomic)
        }

        let iconutil = Process()
        iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        iconutil.arguments = ["-c", "icns", "-o",
                              resources.appendingPathComponent("AppIcon.icns").path, iconset.path]
        try iconutil.run()
        iconutil.waitUntilExit()
        guard iconutil.terminationStatus == 0 else { throw error("iconutil non riuscito") }
        try fm.removeItem(at: iconset)
        print("Icona approvata + simbolo menu ad alta risoluzione generati correttamente.")
    }

    private static func error(_ description: String) -> NSError {
        NSError(domain: "HalleyIconFactory", code: 2,
                userInfo: [NSLocalizedDescriptionKey: description])
    }

    private static func readApprovedImage(at source: URL) throws -> NSImage {
        // Master ad alta risoluzione: mai riespandere la vecchia miniatura
        // WebP in base64, perché introduceva artefatti visibili nel Finder.
        let data = try Data(contentsOf: source)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard digest == expectedSourceSHA256 else {
            throw error("Immagine approvata diversa dall'originale: SHA-256 non corrisponde (\(digest))")
        }
        guard let img = NSImage(data: data), img.isValid else {
            throw error("Impossibile decodificare l'immagine approvata")
        }
        return img
    }

    private static func render(size: Int, approved: NSImage?, template: Bool) throws -> Data {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
                        pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                        samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw error("Impossibile creare la risorsa grafica")
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        graphics.imageInterpolation = .high
        let c = graphics.cgContext
        let design: CGFloat = template ? 100 : 1024
        c.scaleBy(x: CGFloat(size) / design, y: CGFloat(size) / design)
        c.clear(CGRect(x: 0, y: 0, width: design, height: design))
        c.setAllowsAntialiasing(true)
        c.setShouldAntialias(true)

        if template {
            drawMenu(in: c)
        } else if let approved = approved {
            approved.draw(in: NSRect(x: 0, y: 0, width: design, height: design),
                          from: NSRect(origin: .zero, size: approved.size),
                          operation: .sourceOver, fraction: 1.0)
        }
        c.flush()
        NSGraphicsContext.restoreGraphicsState()
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw error("Codifica PNG non riuscita")
        }
        return data
    }

    private static func drawMenu(in c: CGContext) {
        // Tracciato curvo ottenuto dalle sagome della reference approvata:
        // testa piena circolare e due scie affusolate separate.
        // Il vettore viene renderizzato a 256 pixel e ridotto da macOS.
        c.setFillColor(NSColor.black.cgColor)

        let upper = CGMutablePath()
        upper.move(to: CGPoint(x: 18, y: 37))
        upper.addCurve(to: CGPoint(x: 94, y: 89),
                       control1: CGPoint(x: 40, y: 62),
                       control2: CGPoint(x: 68, y: 79))
        upper.addCurve(to: CGPoint(x: 29, y: 39),
                       control1: CGPoint(x: 72, y: 75),
                       control2: CGPoint(x: 49, y: 55))
        upper.addCurve(to: CGPoint(x: 18, y: 37),
                       control1: CGPoint(x: 25, y: 36),
                       control2: CGPoint(x: 22, y: 36))
        upper.closeSubpath()
        c.addPath(upper)
        c.fillPath()

        let lower = CGMutablePath()
        lower.move(to: CGPoint(x: 29, y: 34))
        lower.addCurve(to: CGPoint(x: 88, y: 71),
                       control1: CGPoint(x: 48, y: 53),
                       control2: CGPoint(x: 68, y: 63))
        lower.addCurve(to: CGPoint(x: 38, y: 27),
                       control1: CGPoint(x: 64, y: 60),
                       control2: CGPoint(x: 48, y: 44))
        lower.addCurve(to: CGPoint(x: 29, y: 34),
                       control1: CGPoint(x: 36, y: 30),
                       control2: CGPoint(x: 33, y: 34))
        lower.closeSubpath()
        c.addPath(lower)
        c.fillPath()

        c.fillEllipse(in: CGRect(x: 6, y: 7.5, width: 29.5, height: 29.5))
    }
}
