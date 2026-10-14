import Foundation

// Solo simulazione in memoria. Nessuna URLSession, nessun socket, nessun POST.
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
        // Qui i campi sono forniti ESPLICITAMENTE da test sintetici:
        // index e destinazione reali della firma Halley non sono ancora noti.
        // Il digest andrà ricontrollato prima di un futuro invio reale.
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
