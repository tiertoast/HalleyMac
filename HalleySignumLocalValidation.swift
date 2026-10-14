import Foundation

// Validazioni di ingresso e controllo preliminare dell'output in memoria.
// NON sostituiscono la verifica CMS indipendente eseguita dal motore Signum.
enum HalleySignumLocalValidation {
    static let maximumPDFBytes = 16 * 1024 * 1024
    static let maximumP7MBytes = 20 * 1024 * 1024

    static func acceptsPDF(_ contents: Data) -> Bool {
        contents.count >= 5 && contents.count <= maximumPDFBytes &&
        contents.starts(with: Data("%PDF-".utf8))
    }

    static func plausibleP7M(_ contents: Data) -> Bool {
        contents.count >= 16 && contents.count <= maximumP7MBytes && contents.first == 0x30
    }
}
