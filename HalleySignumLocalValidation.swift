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

    /// Forma di un documento scartato, per capire la causa senza conservarne nulla:
    /// tipo atteso, fascia di dimensione e tipo di intestazione. Mai byte, nomi o indirizzi.
    static func describeRejected(_ contents: Data, kind: HalleySignatureSourceKind) -> String {
        let size: String
        switch contents.count {
        case 0: size = "vuoto"
        case 1..<1024: size = "meno di 1 KiB"
        case 1024..<(1024 * 1024): size = "\(contents.count / 1024) KiB"
        default: size = "\(contents.count / (1024 * 1024)) MiB"
        }
        let limit = maximumSourceBytes(kind)
        return [
            "Documento da firmare scartato (senza contenuto, nomi o indirizzi)",
            "atteso: " + (kind == .pdf ? "PDF" : "busta .p7m firmata"),
            "dimensione: " + size + (contents.count > limit ? " · oltre il limite" : ""),
            "intestazione: " + headerClass(contents),
        ].joined(separator: "\n") + "\n"
    }

    static func headerClass(_ contents: Data) -> String {
        let head = contents.prefix(64)
        let text = String(decoding: head, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if contents.isEmpty { return "vuoto" }
        if head.starts(with: Data("%PDF-".utf8)) { return "PDF" }
        if head.first == 0x30 {
            if head.count > 1, head[head.startIndex + 1] == 0x80 { return "DER/BER a lunghezza indefinita" }
            let oid = Data([0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02])
            return head.prefix(32).range(of: oid) != nil ? "DER SignedData" : "DER senza SignedData"
        }
        if text.hasPrefix("-----begin") { return "PEM (testo)" }
        if text.hasPrefix("<") { return "HTML o XML" }
        if text.hasPrefix("mii") { return "Base64 (testo)" }
        if head.allSatisfy({ $0 == 9 || $0 == 10 || $0 == 13 || (32...126).contains($0) }) { return "altro testo" }
        return "binario sconosciuto"
    }

    static func plausibleP7M(_ contents: Data) -> Bool {
        contents.count >= 16 && contents.count <= maximumP7MBytes && contents.first == 0x30
    }
}
