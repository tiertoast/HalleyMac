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

    // Controllo preliminare di un .p7m gia' firmato (DER, SignedData). La
    // struttura completa e tutte le firme esistenti sono verificate da Signum
    // nel bridge prima di chiedere il PIN.
    static func acceptsSignedEnvelope(_ contents: Data) -> Bool {
        let signedDataOID = Data([0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02])
        return plausibleP7M(contents) &&
            contents.prefix(32).range(of: signedDataOID) != nil
    }

    static func accepts(_ contents: Data, kind: HalleySignatureSourceKind) -> Bool {
        kind == .pdf ? acceptsPDF(contents) : acceptsSignedEnvelope(contents)
    }

    static func maximumSourceBytes(_ kind: HalleySignatureSourceKind) -> Int {
        kind == .pdf ? maximumPDFBytes : maximumP7MBytes
    }

    static func plausibleP7M(_ contents: Data) -> Bool {
        contents.count >= 16 && contents.count <= maximumP7MBytes && contents.first == 0x30
    }
}
