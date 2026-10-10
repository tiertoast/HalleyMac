import AppKit
import Foundation

// Finestra Informazioni indipendente dalla logica del protocollo Halley.
final class HalleyAboutWindow: NSObject {
    static let shared = HalleyAboutWindow()
    private var window: NSWindow?

    func show() {
        if let window = window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let width: CGFloat = 420
        let height: CGFloat = 430
        let created = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        created.title = "Informazioni su HalleyMac"
        created.titleVisibility = .hidden
        created.titlebarAppearsTransparent = true
        created.isReleasedWhenClosed = false
        created.center()
        created.minSize = NSSize(width: width, height: height)
        created.maxSize = created.minSize

        // Finestra Informazioni sempre chiara, con sfondo bianco uniforme.
        // L'aspetto delle altre finestre continua a seguire le impostazioni macOS.
        created.appearance = NSAppearance(named: .aqua)
        let background = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        background.wantsLayer = true
        background.layer?.backgroundColor = NSColor.white.cgColor
        created.contentView = background

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: background.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: background.centerYAnchor, constant: -2),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: background.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: background.trailingAnchor, constant: -24)
        ])

        let icon = NSImageView()
        if let path = Bundle.main.path(forResource: "AppIconPreview", ofType: "png") {
            icon.image = NSImage(contentsOfFile: path)
        }
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 100),
            icon.heightAnchor.constraint(equalToConstant: 100)
        ])
        stack.addArrangedSubview(icon)
        stack.setCustomSpacing(15, after: icon)

        let heading = label("HalleyMac", size: 27, weight: .bold, color: .labelColor)
        stack.addArrangedSubview(heading)

        stack.addArrangedSubview(label("Client macOS indipendente per ambienti Halley",
                                       size: 12.5, color: .secondaryLabelColor))
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        stack.addArrangedSubview(label("Versione \(version) Beta  ·  Build \(build)",
                                       size: 12, weight: .medium, color: .secondaryLabelColor))
        stack.setCustomSpacing(16, after: stack.arrangedSubviews.last!)

        let author = label("Sviluppato da Andrea Oregioni", size: 13,
                           weight: .medium, color: .labelColor)
        stack.addArrangedSubview(author)
        stack.addArrangedSubview(label("GitHub  ·  @tiertoast", size: 12,
                                       color: .secondaryLabelColor))
        stack.setCustomSpacing(15, after: stack.arrangedSubviews.last!)

        let github = NSButton(title: "Apri repository GitHub", target: self,
                              action: #selector(openGitHub))
        github.bezelStyle = .rounded
        github.controlSize = .regular
        github.toolTip = "github.com/tiertoast/HalleyMac"
        stack.addArrangedSubview(github)
        stack.setCustomSpacing(14, after: github)

        let disclaimer = label("Progetto indipendente, non affiliato né ufficialmente\nsupportato da Halley.",
                               size: 11, color: .tertiaryLabelColor)
        disclaimer.maximumNumberOfLines = 2
        disclaimer.alignment = .center
        stack.addArrangedSubview(disclaimer)

        window = created
        NSApp.activate(ignoringOtherApps: true)
        created.makeKeyAndOrderFront(nil)
    }

    private func label(_ text: String, size: CGFloat,
                       weight: NSFont.Weight = .regular,
                       color: NSColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.alignment = .center
        field.lineBreakMode = .byWordWrapping
        field.maximumNumberOfLines = 2
        return field
    }

    @objc private func openGitHub() {
        guard let url = URL(string: "https://github.com/tiertoast/HalleyMac") else { return }
        NSWorkspace.shared.open(url)
    }
}
