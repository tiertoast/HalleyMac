import AppKit
import QuartzCore
import Foundation

// Finestra Informazioni con crediti e illustrazione spaziale a due pannelli.
final class HalleyAboutWindow: NSObject {
    static let shared = HalleyAboutWindow()
    private var window: NSWindow?

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let width: CGFloat = 700
        let height: CGFloat = 420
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
        container.setAccessibilityLabel("Informazioni su HalleyMac")

        // Pannello informativo: in chiaro è bianco; in scuro segue macOS.
        let details = HalleyAdaptiveBackgroundView(frame: .zero)
        details.wantsLayer = true
        details.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(details)

        // Pannello spaziale statico, con la cometa interamente visibile
        // e centrata. Indipendente dall'aspetto chiaro/scuro.
        let space = HalleyCometSpaceView(frame: .zero)
        space.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(space)

        NSLayoutConstraint.activate([
            details.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            details.topAnchor.constraint(equalTo: container.topAnchor),
            details.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            details.widthAnchor.constraint(equalToConstant: 350),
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
            stack.leadingAnchor.constraint(equalTo: details.leadingAnchor, constant: 30),
            stack.trailingAnchor.constraint(equalTo: details.trailingAnchor, constant: -20),
            stack.centerYAnchor.constraint(equalTo: details.centerYAnchor, constant: 10)
        ])

        stack.addArrangedSubview(label("HalleyMac", size: 30, weight: .bold))
        let intro = label("Client macOS indipendente\nper ambienti Halley",
                          size: 14, color: .secondaryLabelColor)
        intro.maximumNumberOfLines = 2
        stack.addArrangedSubview(intro)

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        let metadata = label("Versione \(version) Beta  ·  Build \(build)",
                             size: 12.5, weight: .medium, color: .secondaryLabelColor)
        stack.setCustomSpacing(16, after: intro)
        stack.addArrangedSubview(metadata)

        stack.setCustomSpacing(27, after: metadata)
        stack.addArrangedSubview(label("Sviluppato da Andrea Oregioni",
                                       size: 13, weight: .semibold))
        stack.addArrangedSubview(label("GitHub  ·  @tiertoast",
                                       size: 12.5, color: .secondaryLabelColor))
        stack.setCustomSpacing(12, after: stack.arrangedSubviews.last!)

        let links = NSStackView()
        links.orientation = .horizontal
        links.alignment = .centerY
        links.spacing = 8

        let githubButton = NSButton(title: "Apri repository GitHub", target: self,
                                    action: #selector(openGitHub))
        githubButton.bezelStyle = .rounded
        githubButton.controlSize = .regular
        githubButton.toolTip = "github.com/tiertoast/HalleyMac"
        githubButton.setAccessibilityLabel("Apri il repository GitHub di HalleyMac")
        githubButton.setAccessibilityHelp("Apre la pagina pubblica del progetto nel browser")
        links.addArrangedSubview(githubButton)

        let licenseButton = NSButton(title: "Licenza", target: self,
                                     action: #selector(openLicense))
        licenseButton.bezelStyle = .rounded
        licenseButton.controlSize = .regular
        licenseButton.toolTip = "PolyForm Noncommercial License 1.0.0"
        licenseButton.setAccessibilityLabel("Apri la licenza PolyForm Noncommercial 1.0.0")
        licenseButton.setAccessibilityHelp("Apre il testo ufficiale della licenza nel browser")
        githubButton.nextKeyView = licenseButton
        licenseButton.nextKeyView = githubButton
        created.initialFirstResponder = githubButton
        links.addArrangedSubview(licenseButton)
        stack.addArrangedSubview(links)

        let disclaimer = label(
            "Progetto indipendente, non affiliato né\nufficialmente supportato da Halley.",
            size: 11, color: .secondaryLabelColor
        )
        disclaimer.maximumNumberOfLines = 2
        stack.setCustomSpacing(12, after: links)
        stack.addArrangedSubview(disclaimer)

        let licenseNotice = label("© 2026 Andrea Oregioni\nPolyForm Noncommercial 1.0.0",
                                  size: 10.5, color: .secondaryLabelColor)
        licenseNotice.maximumNumberOfLines = 2
        stack.setCustomSpacing(8, after: disclaimer)
        stack.addArrangedSubview(licenseNotice)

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

    @objc private func openLicense() {
        guard let url = URL(string: "https://polyformproject.org/licenses/noncommercial/1.0.0") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}

// Cometa statica con trasparenza sullo sfondo CoreGraphics.
private final class HalleyCometSpaceView: NSView {
    private let comet = NSImageView(frame: .zero)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true

        if let filename = Bundle.main.path(forResource: "CometAbout", ofType: "png") {
            comet.image = NSImage(contentsOfFile: filename)
        }
        comet.imageScaling = .scaleProportionallyUpOrDown
        // Immagine decorativa: le informazioni sono già nel pannello testuale.
        comet.setAccessibilityElement(false)
        comet.wantsLayer = true
        comet.translatesAutoresizingMaskIntoConstraints = false
        addSubview(comet)

        // La risorsa CometAbout.png include già la trasparenza del fondale.
        NSLayoutConstraint.activate([
            comet.widthAnchor.constraint(equalToConstant: 255),
            comet.heightAnchor.constraint(equalToConstant: 255),
            comet.centerXAnchor.constraint(equalTo: centerXAnchor, constant: 10),
            comet.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 0)
        ])

        let fade = CAGradientLayer()
        fade.type = .radial
        fade.colors = [
            NSColor.white.cgColor,
            NSColor.white.withAlphaComponent(0.98).cgColor,
            NSColor.white.withAlphaComponent(0.76).cgColor,
            NSColor.white.withAlphaComponent(0).cgColor
        ]
        fade.locations = [0.0, 0.42, 0.70, 1.0]
        fade.startPoint = CGPoint(x: 0.50, y: 0.50)
        fade.endPoint = CGPoint(x: 1.03, y: 0.98)
        comet.layer?.mask = fade
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        comet.layer?.mask?.frame = comet.bounds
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

        // Le stelle sono disegnate in posizioni deterministiche.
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
