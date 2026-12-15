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

/// Versione estesa dell'icona: fondale a nebulosa, sfera e tre fasci di vetro
/// che proseguono fuori dal riquadro. Fasci, sfera, nebulosa e stelle galleggiano
/// lentamente (ciclo di 12 secondi); fermi se «Riduci movimento» è attivo.
final class HalleyCometSpaceView: NSView {
    static let loopDuration: Double = 12
    private let scale: CGFloat = 0.36
    private let sphereAnchor = CGPoint(x: 92, y: 118)
    private var built = false
    private var timer: Timer?
    private var start = Date()
    private let comet = CALayer()
    private var beamLayers: [CALayer] = []
    private var nebulae: [(layer: CALayer, origin: CGPoint, phase: Double)] = []
    private var stars: [(layer: CALayer, base: Float, phase: Double, period: Double)] = []
    private let starField = CALayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        setAccessibilityElement(false) // decorativa: le informazioni sono nel pannello testuale
    }
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        if !built, bounds.width > 0 { build(); apply(time: 0) }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate(); timer = nil
        guard window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        start = Date()
        let tick = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.apply(time: Date().timeIntervalSince(self.start))
        }
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a).cgColor
    }

    private func build() {
        built = true
        guard let root = layer else { return }
        let background = CAGradientLayer()
        background.frame = bounds
        background.colors = [Self.rgb(0.05, 0.06, 0.20), Self.rgb(0.16, 0.09, 0.34)]
        background.startPoint = CGPoint(x: 0.5, y: 0)
        background.endPoint = CGPoint(x: 0.5, y: 1)
        root.addSublayer(background)

        // Nebulosa: gli stessi tre colori dello strato «Nebulosa» dell'icona.
        let clouds: [(CGPoint, CGFloat, CGColor, Double)] = [
            (CGPoint(x: bounds.width * 0.78, y: bounds.height * 0.80), 300, Self.rgb(0.54, 0.31, 0.85, 0.80), 0),
            (CGPoint(x: bounds.width * 0.18, y: bounds.height * 0.18), 280, Self.rgb(0.18, 0.36, 0.82, 0.70), 2.1),
            (CGPoint(x: bounds.width * 0.55, y: bounds.height * 0.47), 180, Self.rgb(0.76, 0.36, 0.77, 0.35), 4.2),
        ]
        for (center, radius, color, phase) in clouds {
            let cloud = CAGradientLayer()
            cloud.type = .radial
            cloud.colors = [color, color.copy(alpha: 0)!]
            cloud.startPoint = CGPoint(x: 0.5, y: 0.5)
            cloud.endPoint = CGPoint(x: 1, y: 1)
            cloud.frame = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            root.addSublayer(cloud)
            nebulae.append((cloud, cloud.position, phase))
        }

        // Stelle in posizioni fisse (generatore deterministico), con scintillio.
        starField.frame = bounds.insetBy(dx: -20, dy: -20)
        root.addSublayer(starField)
        var state: UInt64 = 0x6a09e667f3bcc909
        func next() -> CGFloat {
            state = 6364136223846793005 &* state &+ 1442695040888963407
            return CGFloat((state >> 32) & 0xffff) / 65535.0
        }
        let periods: [Double] = [3, 4, 6, 12]
        for index in 0..<120 {
            let size: CGFloat = index % 17 == 0 ? 2.6 : 0.8 + next() * 1.1
            let star = CALayer()
            star.frame = CGRect(x: next() * starField.bounds.width, y: next() * starField.bounds.height,
                                width: size, height: size)
            star.cornerRadius = size / 2
            star.backgroundColor = NSColor.white.cgColor
            if index % 17 == 0 {
                star.shadowColor = NSColor.white.cgColor; star.shadowRadius = 3; star.shadowOpacity = 0.9
                star.shadowOffset = .zero
            }
            starField.addSublayer(star)
            stars.append((star, Float(0.35 + next() * 0.55), Double(next()) * 2 * .pi, periods[index % periods.count]))
        }

        // Cometa: fasci e sfera nello stesso contenitore, che galleggia attorno alla sfera.
        comet.frame = bounds
        comet.anchorPoint = CGPoint(x: sphereAnchor.x / bounds.width, y: sphereAnchor.y / bounds.height)
        comet.position = sphereAnchor
        root.addSublayer(comet)
        let far = CGPoint(x: sphereAnchor.x + 420, y: sphereAnchor.y + 420)
        // Fasci e loro livelli molto più grandi del pannello: durante il movimento
        // il bordo non scopre mai lo sfondo.
        let beamFrame = bounds.insetBy(dx: -300, dy: -300)
        let local = CGPoint(x: sphereAnchor.x - beamFrame.minX, y: sphereAnchor.y - beamFrame.minY)
        let localFar = CGPoint(x: far.x - beamFrame.minX, y: far.y - beamFrame.minY)
        for polygon in HalleyCometGeometry.extendedBeams(by: 4) {
            let mask = CAShapeLayer()
            mask.path = HalleyCometGeometry.path(polygon, scale: scale, sphereAt: local)
            let beam = CAGradientLayer()
            beam.frame = beamFrame
            beam.colors = [Self.rgb(1, 1, 1, 0.34), Self.rgb(0.88, 0.85, 1, 0.20), Self.rgb(0.80, 0.78, 1, 0.04)]
            beam.locations = [0, 0.45, 1]
            beam.startPoint = CGPoint(x: local.x / beamFrame.width, y: local.y / beamFrame.height)
            beam.endPoint = CGPoint(x: localFar.x / beamFrame.width, y: localFar.y / beamFrame.height)
            beam.mask = mask
            comet.addSublayer(beam)
            beamLayers.append(beam)
        }

        let radius = HalleyCometGeometry.sphereRadius * scale
        let disc = CGRect(x: sphereAnchor.x - radius, y: sphereAnchor.y - radius, width: radius * 2, height: radius * 2)
        let glow = CALayer()
        glow.frame = disc
        glow.cornerRadius = radius
        glow.backgroundColor = Self.rgb(0.93, 0.92, 1)
        glow.shadowColor = Self.rgb(0.62, 0.50, 1)
        glow.shadowRadius = 26; glow.shadowOpacity = 0.95; glow.shadowOffset = .zero
        comet.addSublayer(glow)
        // Sfera di vetro: bianco pieno al centro, bordo leggermente lilla, riflesso in alto.
        let sphere = CAGradientLayer()
        sphere.type = .radial
        sphere.frame = disc
        sphere.cornerRadius = radius
        sphere.masksToBounds = true
        sphere.colors = [Self.rgb(1, 1, 1), Self.rgb(0.97, 0.96, 1), Self.rgb(0.80, 0.78, 0.95)]
        sphere.locations = [0, 0.62, 1]
        sphere.startPoint = CGPoint(x: 0.40, y: 0.62)
        sphere.endPoint = CGPoint(x: 1.05, y: 1.05)
        comet.addSublayer(sphere)
        let highlight = CAGradientLayer()
        highlight.type = .radial
        highlight.frame = CGRect(x: disc.minX + radius * 0.35, y: disc.minY + radius * 1.05,
                                 width: radius * 0.9, height: radius * 0.6)
        highlight.colors = [Self.rgb(1, 1, 1, 0.9), Self.rgb(1, 1, 1, 0)]
        highlight.startPoint = CGPoint(x: 0.5, y: 0.5)
        highlight.endPoint = CGPoint(x: 1, y: 1)
        comet.addSublayer(highlight)
    }

    /// Stato al tempo `time` (secondi): tutti i periodi dividono 12 s, quindi il ciclo si chiude.
    func apply(time: Double) {
        guard built else { return }
        func wave(_ period: Double, _ phase: Double = 0) -> CGFloat { CGFloat(sin(2 * .pi * time / period + phase)) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var transform = CATransform3DMakeTranslation(4 * wave(12), 6 * wave(6, 0.6), 0)
        transform = CATransform3DRotate(transform, 0.022 * wave(12, 1.3), 0, 0, 1)
        comet.transform = transform
        for (index, beam) in beamLayers.enumerated() {
            beam.opacity = Float(0.86 + 0.14 * wave(4, Double(index) * 2.1))
        }
        for cloud in nebulae {
            cloud.layer.position = CGPoint(x: cloud.origin.x + 14 * wave(12, cloud.phase),
                                           y: cloud.origin.y + 10 * wave(6, cloud.phase + 1))
            cloud.layer.opacity = Float(0.85 + 0.15 * wave(12, cloud.phase + 2))
        }
        starField.transform = CATransform3DMakeTranslation(-8 * wave(12, 0.4), 5 * wave(12, 2.0), 0)
        for star in stars {
            star.layer.opacity = star.base * Float(0.65 + 0.35 * wave(star.period, star.phase))
        }
        CATransaction.commit()
    }
}
