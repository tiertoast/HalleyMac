import Foundation
import CryptoKit

// Simulazione offline: multipart condiviso su spool temporaneo, poi rimosso.
// Nessuna URLSession, nessun socket, nessun POST.
enum HalleyCAdESSimulatedTransport {
    case http(Int, endpointTrusted: Bool)
    case connectionLost
}

struct HalleyCAdESSimulationReport {
    let wouldCreateMultipartBytes: Int
    let wouldCreateFields: [String]
    let resultingPhase: HalleyCAdESUploadPhase

    var summary: String {
        "Multipart simulato: \(wouldCreateMultipartBytes) byte; stato: \(resultingPhase.rawValue); nessuna POST eseguita."
    }
}

enum HalleyCAdESUploadSimulator {
    static func run(record: HalleyCAdESUploadRecord, signedDocument: Data,
                    explicitIndex: Int, explicitDestination: String,
                    filename: String, transport: HalleyCAdESSimulatedTransport) throws
                    -> HalleyCAdESSimulationReport {
        guard record.isValid, record.phase == .signedLocally,
              signedDocument.count == record.signedBytes else {
            throw HalleyCAdESUploadStateError.invalidMetadata
        }
        // Anche un file diverso con IDENTICA dimensione non deve essere
        // simulato come l'originale firmato e registrato nel Portachiavi.
        let actualDigest = SHA256.hash(data: signedDocument)
            .map { String(format: "%02x", $0) }.joined()
        guard actualDigest == record.signedSHA256 else {
            throw HalleyCAdESUploadStateError.invalidMetadata
        }
        // Qui i campi sono forniti ESPLICITAMENTE da test sintetici:
        // La destinazione reale è risolta separatamente da arg5/arg8; indice ordinario 1.
        // Un eventuale invio REALE deve comunque ricontrollare hash e identità
        // del file, subito prima della POST, senza affidarsi a questo simulatore.
        let draft = HalleyCAdESUploadDraft(
            recordID: record.recordID, index: explicitIndex,
            destination: explicitDestination, filename: filename,
            signedDocument: signedDocument)
        let body = try draft.multipartBody(boundary: "HalleyMacOFFLINEonlyBoundary1234")
        var localCopy = record // Nessuna mutazione del record persistente.
        try localCopy.markAttempted()
        switch transport {
        case .connectionLost:
            try localCopy.transportFailedOrTimedOut()
        case .http(let status, let trusted):
            try localCopy.observeHTTP(status: status, trustedEndpoint: trusted)
        }
        return HalleyCAdESSimulationReport(
            wouldCreateMultipartBytes: body.count,
            wouldCreateFields: ["nrec", "destinazione-\(explicitIndex)", "file-\(explicitIndex)"],
            resultingPhase: localCopy.phase)
    }
}
