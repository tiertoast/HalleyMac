import AppKit
import CoreGraphics
import Foundation

// Simbolo della barra dei menu, da tracciato vettoriale. L'icona dell'app viene da
// Assets/AppIcon.icon (Icon Composer, compilata con actool in build.sh) e la
// finestra Informazioni la mostra direttamente.
@main
enum HalleyIconFactory {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            throw error("Uso: halley-icons <Resources>")
        }
        let resources = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        // Template ad alta risoluzione per la barra dei menu Retina.
        for (side, name) in [(22, "MenuBarTemplate.png"), (44, "MenuBarTemplate@2x.png"), (256, "MenuBarTemplate_256.png")] {
            try renderMenuTemplate(size: side).write(to: resources.appendingPathComponent(name), options: .atomic)
        }
        print("Simbolo della barra dei menu generato correttamente.")
    }

    private static func error(_ description: String) -> NSError {
        NSError(domain: "HalleyIconFactory", code: 2,
                userInfo: [NSLocalizedDescriptionKey: description])
    }

    private static func renderMenuTemplate(size: Int) throws -> Data {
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
        let design: CGFloat = 100
        c.scaleBy(x: CGFloat(size) / design, y: CGFloat(size) / design)
        c.clear(CGRect(x: 0, y: 0, width: design, height: design))
        c.setAllowsAntialiasing(true)
        c.setShouldAntialias(true)
        drawMenu(in: c)
        c.flush()
        NSGraphicsContext.restoreGraphicsState()
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw error("Codifica PNG non riuscita")
        }
        return data
    }

    /// Stessa geometria dell'icona, semplificata per 16–22 pt: sfera piena e tre
    /// spicchi (centrale largo e pieno, esterni stretti e più leggeri) chiusi da un arco.
    private static func drawMenu(in c: CGContext) {
        let g = HalleyCometGeometry.self
        let center = CGPoint(x: 22, y: 22)
        let reach: CGFloat = 76
        // Direzioni dei bordi dei fasci viste dal centro della sfera (asse y verso l'alto).
        func angle(_ p: CGPoint) -> CGFloat { atan2(g.sphereCenter.y - p.y, p.x - g.sphereCenter.x) }
        let top = angle(CGPoint(x: 431.62, y: 0)), innerTop = angle(CGPoint(x: 711.29, y: 0))
        let innerBottom = angle(CGPoint(x: 1024, y: 312.71)), bottom = angle(CGPoint(x: 1024, y: 594.58))
        let gap: CGFloat = 0.045
        func wedge(_ from: CGFloat, _ to: CGFloat, alpha: CGFloat) {
            c.setFillColor(NSColor.black.withAlphaComponent(alpha).cgColor)
            c.move(to: center)
            c.addArc(center: center, radius: reach, startAngle: from, endAngle: to, clockwise: true)
            c.closePath(); c.fillPath()
        }
        wedge(top, innerTop + gap, alpha: 0.55)
        wedge(innerTop, innerBottom, alpha: 0.9)
        wedge(innerBottom - gap, bottom, alpha: 0.55)
        // Spazio trasparente attorno alla sfera, poi la sfera piena.
        let radius: CGFloat = 16
        c.setBlendMode(.clear)
        c.fillEllipse(in: CGRect(x: center.x - radius - 4, y: center.y - radius - 4, width: (radius + 4) * 2, height: (radius + 4) * 2))
        c.setBlendMode(.normal)
        c.setFillColor(NSColor.black.cgColor)
        c.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}
