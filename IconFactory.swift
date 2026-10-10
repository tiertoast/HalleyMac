import AppKit
import CoreGraphics
import CryptoKit
import Foundation

// La sorgente dell'icona principale è l'immagine approvata, NON un ridisegno.
// La cometa della barra dei menu è invece un glifo monocromatico vettoriale.
@main
enum HalleyIconFactory {
    private static let expectedSourceSHA256 =
        "2116f458f06a696487f46b91d65905547318ab103002437ae1282b2d67fe0af6"

    static func main() throws {
        guard CommandLine.arguments.count == 3 else {
            throw error("Uso: halley-icons <Resources> <AppIconApproved.webp.b64>")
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
        try render(size: 256, approved: approved, template: false)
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
        let encoded = try String(contentsOf: source, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: encoded) else {
            throw error("Immagine approvata: base64 non valido")
        }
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
        c.setFillColor(NSColor.black.cgColor)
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
