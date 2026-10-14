import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Osservazione della risposta HTTP alla futura POST CAdES.
// Non definisce il contratto di accettazione applicativa di Halley,
// non invia richieste e non interpreta testo generico (es. "OK") come ricevuta.
enum HalleyCAdESReceiptProblem: String, Equatable {
    case transport, endpoint, status, oversizedResponse
}

enum HalleyCAdESReceiptObservation: Equatable {
    case httpAcceptedUnverified
    case uncertain(HalleyCAdESReceiptProblem)

    // NON esiste un caso "confirmed" finché il vero ACK Halley non è noto.
    var authorizesDeletionOrRetry: Bool { false }
}

enum HalleyCAdESReceiptPolicy {
    static let maximumResponseBytes = 4096

    static func evaluate(response: HTTPURLResponse?, data: Data?, error: Error?,
                         expectedHost: String, expectedPath: String)
        -> HalleyCAdESReceiptObservation {
        // Un server può aver concluso l'operazione prima del timeout: fail closed.
        guard error == nil else { return .uncertain(.transport) }
        guard !expectedHost.isEmpty, expectedPath.hasPrefix("/"),
              !expectedPath.contains("?"), !expectedPath.contains("#"),
              let response, let url = response.url,
              url.scheme?.lowercased() == "https", url.port == nil,
              url.user == nil, url.password == nil,
              url.host?.lowercased() == expectedHost.lowercased(),
              url.path == expectedPath, url.query == nil, url.fragment == nil else {
            return .uncertain(.endpoint)
        }
        guard response.statusCode == 200 else { return .uncertain(.status) }
        guard (data?.count ?? 0) <= maximumResponseBytes else {
            return .uncertain(.oversizedResponse)
        }
        // Neppure HTTP 200 + "OK" è una conferma CAdES dimostrata.
        return .httpAcceptedUnverified
    }
}
