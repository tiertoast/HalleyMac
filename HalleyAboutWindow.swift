import AppKit
import QuartzCore
import Foundation

// Finestra Informazioni a due pannelli. La cometa usa ESATTAMENTE
// l'artwork approvato, mentre la nebulosa estende lo sfondo nello spazio.
final class HalleyAboutWindow: NSObject {
    static let shared = HalleyAboutWindow()
    private var window: NSWindow?

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let width: CGFloat = 900
        let height: CGFloat = 540
        let created = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        created.title = "Informazioni su HalleyMac"
        created.titleVisibility = .hidden
        created.titlebarAppearsTransparent = true
        created.isReleasedWhenClosed = false
        created.minSize = NSSize(width: width, height: height)
        created.maxSize = created.minSize
        created.center()

        let container = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        container.wantsLayer = true
        created.contentView = container

        // Pannello informativo: in chiaro è bianco; in scuro segue macOS.
        let details = HalleyAdaptiveBackgroundView(frame: .zero)
        details.wantsLayer = true
        details.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(details)

        // Pannello grafico: universo più ampio dell'icona, con una cometa
        // originale e un moto lento. Non cambia in base al tema scelto.
        let space = HalleyCometSpaceView(frame: .zero)
        space.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(space)

        NSLayoutConstraint.activate([
            details.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            details.topAnchor.constraint(equalTo: container.topAnchor),
            details.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            details.widthAnchor.constraint(equalToConstant: 440),
            space.leadingAnchor.constraint(equalTo: details.trailingAnchor),
            space.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            space.topAnchor.constraint(equalTo: container.topAnchor),
            space.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11
        stack.translatesAutoresizingMaskIntoConstraints = false
        details.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: details.leadingAnchor, constant: 39),
            stack.trailingAnchor.constraint(equalTo: details.trailingAnchor, constant: -34),
            stack.centerYAnchor.constraint(equalTo: details.centerYAnchor, constant: 17)
        ])

        stack.addArrangedSubview(label("HalleyMac", size: 34, weight: .bold))
        let intro = label("Client macOS indipendente\nper ambienti Halley",
                          size: 16, color: .secondaryLabelColor)
        intro.maximumNumberOfLines = 2
        stack.addArrangedSubview(intro)

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        let metadata = label("Versione \(version) Beta  ·  Build \(build)",
                             size: 12.5, weight: .medium, color: .secondaryLabelColor)
        stack.setCustomSpacing(16, after: intro)
        stack.addArrangedSubview(metadata)

        stack.setCustomSpacing(39, after: metadata)
        stack.addArrangedSubview(label("Sviluppato da Andrea Oregioni",
                                       size: 13, weight: .semibold))
        stack.addArrangedSubview(label("GitHub  ·  @tiertoast",
                                       size: 12.5, color: .secondaryLabelColor))
        stack.setCustomSpacing(12, after: stack.arrangedSubviews.last!)

        let button = NSButton(title: "Apri repository GitHub", target: self,
                              action: #selector(openGitHub))
        button.bezelStyle = .rounded
        button.controlSize = .regular
        button.toolTip = "github.com/tiertoast/HalleyMac"
        stack.addArrangedSubview(button)

        let disclaimer = label(
            "Progetto indipendente, non affiliato né\nufficialmente supportato da Halley.",
            size: 11, color: .tertiaryLabelColor
        )
        disclaimer.maximumNumberOfLines = 2
        stack.setCustomSpacing(22, after: button)
        stack.addArrangedSubview(disclaimer)

        window = created
        NSApp.activate(ignoringOtherApps: true)
        created.makeKeyAndOrderFront(nil)
    }

    private func label(_ value: String, size: CGFloat,
                       weight: NSFont.Weight = .regular,
                       color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: value)
        field.font = NSFont.systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.alignment = .left
        field.lineBreakMode = .byWordWrapping
        field.maximumNumberOfLines = 2
        return field
    }

    @objc private func openGitHub() {
        guard let url = URL(string: "https://github.com/tiertoast/HalleyMac") else { return }
        NSWorkspace.shared.open(url)
    }
}

// Disegno leggero: CoreGraphics prepara lo sfondo, Core Animation sposta
// lentamente la cometa, SENZA cambiare o ricreare l'immagine autorizzata.
private final class HalleyCometSpaceView: NSView {
    private let comet = NSImageView(frame: .zero)
    private var animationActive = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true

        if let filename = Bundle.main.path(forResource: "AppIconPreview", ofType: "png") {
            comet.image = NSImage(contentsOfFile: filename)
        }
        comet.imageScaling = .scaleAxesIndependently
        comet.wantsLayer = true
        comet.translatesAutoresizingMaskIntoConstraints = false
        addSubview(comet)

        // L'opera originale è più grande del pannello e svanisce ai bordi:
        // nessuna cornice quadrata visibile, solo cometa dentro la nebulosa.
        NSLayoutConstraint.activate([
            comet.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 1.42),
            comet.heightAnchor.constraint(equalTo: widthAnchor, multiplier: 1.42),
            comet.centerXAnchor.constraint(equalTo: centerXAnchor, constant: 54),
            comet.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 18)
        ])

        let fade = CAGradientLayer()
        fade.type = .radial
        fade.colors = [
            NSColor.white.cgColor,
            NSColor.white.withAlphaComponent(0.98).cgColor,
            NSColor.white.withAlphaComponent(0.76).cgColor,
            NSColor.white.withAlphaComponent(0).cgColor
        ]
        fade.locations = [0.0, 0.42, 0.65, 1.0]
        fade.startPoint = CGPoint(x: 0.46, y: 0.55)
        fade.endPoint = CGPoint(x: 0.98, y: 0.99)
        comet.layer?.mask = fade
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        comet.layer?.mask?.frame = comet.bounds
        if !animationActive, window != nil {
            animationActive = true
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let hover = CABasicAnimation(keyPath: "transform.translation.y")
                hover.fromValue = -8
                hover.toValue = 8
                hover.duration = 9
                hover.autoreverses = true
                hover.repeatCount = .infinity
                hover.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                comet.layer?.add(hover, forKey: "slowCometDrift")
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let bounds = self.bounds
        let space = CGColorSpaceCreateDeviceRGB()
        ctx.saveGState()
        ctx.setFillColor(NSColor(calibratedRed: 0.035, green: 0.032, blue: 0.11, alpha: 1).cgColor)
        ctx.fill(bounds)

        func glow(at point: CGPoint, radius: CGFloat, rgb: (CGFloat, CGFloat, CGFloat),
                  strength: CGFloat) {
            let colors = [
                NSColor(calibratedRed: rgb.0, green: rgb.1, blue: rgb.2,
                        alpha: strength).cgColor,
                NSColor(calibratedRed: rgb.0, green: rgb.1, blue: rgb.2,
                        alpha: strength * 0.31).cgColor,
                NSColor(calibratedRed: rgb.0, green: rgb.1, blue: rgb.2,
                        alpha: 0).cgColor
            ] as CFArray
            guard let gradient = CGGradient(colorsSpace: space, colors: colors,
                                            locations: [0.0, 0.36, 1.0]) else { return }
            ctx.drawRadialGradient(gradient, startCenter: point, startRadius: 2,
                                   endCenter: point, endRadius: radius,
                                   options: [])
        }

        glow(at: CGPoint(x: bounds.width * 0.14, y: bounds.height * 0.36),
             radius: 260, rgb: (0.42, 0.07, 0.63), strength: 0.74)
        glow(at: CGPoint(x: bounds.width * 0.84, y: bounds.height * 0.68),
             radius: 315, rgb: (0.03, 0.34, 0.86), strength: 0.68)
        glow(at: CGPoint(x: bounds.width * 0.72, y: bounds.height * 0.13),
             radius: 240, rgb: (0.61, 0.08, 0.72), strength: 0.54)

        // Distribuzione riproducibile: nessun timer di disegno né CPU in background.
        var state: UInt64 = 0x6a09e667f3bcc909
        func next() -> CGFloat {
            state = 6364136223846793005 &* state &+ 1442695040888963407
            return CGFloat((state >> 32) & 0xffff) / 65535.0
        }
        for index in 0..<170 {
            let x = next() * bounds.width
            let y = next() * bounds.height
            let radius: CGFloat = index % 19 == 0 ? 1.4 : 0.35 + next() * 0.55
            let alpha = 0.22 + next() * 0.48
            ctx.setFillColor(NSColor.white.withAlphaComponent(alpha).cgColor)
            ctx.fillEllipse(in: CGRect(x: x, y: y, width: radius * 2,
                                       height: radius * 2))
        }
        ctx.restoreGState()
    }
}
