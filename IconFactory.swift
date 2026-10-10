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
        // Sagome ricavate dalla reference approvata dall'utente:
        // testa tonda e DUE scie scure distinte, non il vecchio simbolo.
        // Le coordinate sono vettoriali nel riquadro 100×100.
        let contours: [[CGPoint]] = [
            [CGPoint(x: 25.7, y: 34.7), CGPoint(x: 15.8, y: 34.7),
             CGPoint(x: 9.5, y: 30.2), CGPoint(x: 6.8, y: 24.8),
             CGPoint(x: 6.8, y: 18.5), CGPoint(x: 12.2, y: 10.4),
             CGPoint(x: 22.1, y: 8.6), CGPoint(x: 27.5, y: 10.4),
             CGPoint(x: 32, y: 14.9), CGPoint(x: 33.8, y: 26.6),
             CGPoint(x: 31.1, y: 31.1)],
            [CGPoint(x: 94.1, y: 88.7), CGPoint(x: 69.8, y: 78.8),
             CGPoint(x: 44.6, y: 64.4), CGPoint(x: 30.2, y: 53.6),
             CGPoint(x: 14.9, y: 37.4), CGPoint(x: 17.6, y: 39.2),
             CGPoint(x: 26.6, y: 38.3), CGPoint(x: 45.5, y: 56.3),
             CGPoint(x: 65.3, y: 71.6)],
            [CGPoint(x: 87.8, y: 70.7), CGPoint(x: 59.9, y: 59.0),
             CGPoint(x: 35.6, y: 42.8), CGPoint(x: 30.2, y: 37.4),
             CGPoint(x: 34.7, y: 33.8), CGPoint(x: 37.4, y: 26.6),
             CGPoint(x: 59.9, y: 51.8)]
        ]
        c.setFillColor(NSColor.black.cgColor)
        for points in contours {
            guard let first = points.first else { continue }
            let shape = CGMutablePath()
            shape.move(to: first)
            for p in points.dropFirst() { shape.addLine(to: p) }
            shape.closeSubpath()
            c.addPath(shape)
            c.fillPath()
        }
    }
}
