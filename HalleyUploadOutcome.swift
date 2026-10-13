import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Tutte le risposte diverse da HTTP 200 + OK esatto, provenienti dall'endpoint
// previsto, restano INCERTE: il server potrebbe aver gia' elaborato la POST.
enum HalleyUploadFailure: String, Equatable {
    case transport = "upload.failure_transport"
    case unexpectedEndpoint = "upload.failure_endpoint"
    case unexpectedStatus = "upload.failure_status"
    case invalidAcknowledgment = "upload.failure_ack"

    var message: String {
        switch self {
        case .transport: return "Connessione interrotta o scaduta."
        case .unexpectedEndpoint: return "La risposta non proviene dall'indirizzo Halley previsto."
        case .unexpectedStatus: return "Il server non ha risposto con HTTP 200."
        case .invalidAcknowledgment: return "Il server non ha confermato con OK."
        }
    }
}

enum HalleyUploadOutcome: Equatable {
    case acknowledged
    case uncertain(HalleyUploadFailure)
}

enum HalleyUploadOutcomePolicy {
    static let maximumAcknowledgmentBytes = 1024

    static func evaluate(response: HTTPURLResponse?, data: Data?, error: Error?,
                         expectedHost: String, expectedPath: String) -> HalleyUploadOutcome {
        // Anche se arrivassero contemporaneamente dati validi, un errore di
        // trasporto lascia dubbio l'esito. Nessun tentativo di reinvio.
        guard error == nil else { return .uncertain(.transport) }
        guard let response = response, let url = response.url,
              url.scheme?.lowercased() == "https", url.port == nil,
              url.user == nil, url.password == nil,
              url.host?.lowercased() == expectedHost.lowercased(),
              url.path == expectedPath, url.query == nil,
              url.fragment == nil else { return .uncertain(.unexpectedEndpoint) }
        guard response.statusCode == 200 else { return .uncertain(.unexpectedStatus) }
        guard let data = data, data.count <= maximumAcknowledgmentBytes,
              HalleyStartMessage.acknowledges(data) else {
            return .uncertain(.invalidAcknowledgment)
        }
        return .acknowledged
    }
}
