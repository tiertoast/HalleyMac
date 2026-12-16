import CoreGraphics

/// Geometria della cometa, la stessa di Assets/AppIcon.icon: spazio 1024×1024
/// con l'origine in alto a sinistra. Usata dal pannello Informazioni e dal
/// simbolo della barra dei menu.
enum HalleyCometGeometry {
    static let side: CGFloat = 1024
    static let sphereCenter = CGPoint(x: 274.72, y: 749.28)
    static let sphereRadius: CGFloat = 113.96
    /// Fasci in ordine: esterno alto, centrale (il più largo), esterno basso.
    static let beams: [[CGPoint]] = [
        [CGPoint(x: 167.9, y: 709.58), CGPoint(x: 431.62, y: 0), CGPoint(x: 1024, y: 0), sphereCenter],
        [CGPoint(x: 220.22, y: 706.97), CGPoint(x: 711.29, y: 0), CGPoint(x: 1024, y: 0),
         CGPoint(x: 1024, y: 312.71), CGPoint(x: 317.03, y: 803.78), sphereCenter],
        [sphereCenter, CGPoint(x: 1024, y: 0), CGPoint(x: 1024, y: 594.58), CGPoint(x: 314.13, y: 856.21)],
    ]

    /// Allunga i fasci oltre il bordo dell'icona: i vertici sul bordo si
    /// allontanano dal centro della sfera di `factor`, quelli vicini restano.
    static func extendedBeams(by factor: CGFloat) -> [[CGPoint]] {
        beams.map { polygon in
            polygon.map { p in
                guard p.x >= side - 0.5 || p.y <= 0.5 else { return p }
                return CGPoint(x: sphereCenter.x + (p.x - sphereCenter.x) * factor,
                               y: sphereCenter.y + (p.y - sphereCenter.y) * factor)
            }
        }
    }

    /// Converte un punto dell'icona in coordinate con l'origine in basso a sinistra.
    static func point(_ p: CGPoint, scale: CGFloat, sphereAt anchor: CGPoint) -> CGPoint {
        CGPoint(x: anchor.x + (p.x - sphereCenter.x) * scale,
                y: anchor.y + (sphereCenter.y - p.y) * scale)
    }

    static func path(_ polygon: [CGPoint], scale: CGFloat, sphereAt anchor: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: polygon.map { point($0, scale: scale, sphereAt: anchor) })
        path.closeSubpath()
        return path
    }
}
