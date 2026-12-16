import Foundation

// Firma di più file dal gestionale (osservata su Halley Cloud il 2026-12-16,
// protocollo, due PDF): un solo comando funz=firma con un solo nrec, ma arg1
// punta a un elenco .tmp sul portale invece che al documento. L'elenco ha un
// URL per riga (CRLF), ciascuno con la stessa forma dell'arg1 di una firma
// singola. arg2 è la stessa riga di comando Windows, con l'elenco al posto del
// documento. Nessun valore finisce in log, alert o descrizioni.
struct HalleyLocalSignatureBatchInput: CustomStringConvertible, CustomDebugStringConvertible {
    var description: String { "HalleyLocalSignatureBatchInput(pin: \(halleyPIN == nil ? "assente" : "<oscurato>"))" }
    var debugDescription: String { description }
    let recordID: String
    let listURL: URL
    let halleyPIN: String?

    // Stesso limite prudenziale degli allegati multipart (HalleySigningMultipartWriter).
    static let maximumDocuments = HalleySigningMultipartWriter.maximumAttachments
    static let maximumListBytes = 64 * 1024

    static func parse(_ raw: String, host: String) throws -> Self {
        guard let listURL = HalleyInstructionShape.listURL(in: raw, host: host) else {
            throw HalleyLocalSignatureError.unsafePDF
        }
        let fields = try HalleyLocalSignatureInput.scan(raw, host: host)
        guard fields.source == listURL.absoluteString || URL(string: fields.source)?.path == listURL.path else {
            throw HalleyLocalSignatureError.unsafePDF
        }
        return Self(recordID: fields.record, listURL: listURL,
                    halleyPIN: fields.command.flatMap {
                        HalleyLocalSignatureInput.pinFromWindowsCommand($0, sourceName: listURL.lastPathComponent)
                    })
    }

    /// Documenti dell'elenco, nell'ordine di Halley. Ogni URL deve superare gli
    /// stessi controlli della firma singola; nomi (e nomi firmati) tutti diversi.
    static func documents(in data: Data, host: String) throws -> [URL] {
        guard !data.isEmpty, data.count <= maximumListBytes,
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252) else {
            throw HalleyLocalSignatureError.missingPDF
        }
        let lines = text.split(whereSeparator: { $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard (1...maximumDocuments).contains(lines.count) else { throw HalleyLocalSignatureError.missingPDF }
        let urls = try lines.map { try HalleyLocalSignatureInput.safeSourceURL($0, host: host) }
        var names = Set<String>(), signedNames = Set<String>()
        for url in urls {
            guard HalleySignatureSourceKind.of(url.lastPathComponent) != nil,
                  let signed = HalleyCAdESSignedFilename.fromSourceURL(url),
                  names.insert(url.lastPathComponent.lowercased()).inserted,
                  signedNames.insert(signed.lowercased()).inserted else {
                throw HalleyLocalSignatureError.duplicateCritical
            }
        }
        return urls
    }
}
