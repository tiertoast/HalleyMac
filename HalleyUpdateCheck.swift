import Foundation

// Avviso di nuova versione: legge l'elenco delle release pubbliche su GitHub e
// confronta versione e build con l'app installata. Non scarica e non installa
// nulla; la richiesta non porta cookie né dati dell'utente o di Halley.
struct HalleyAvailableUpdate: Equatable {
    let version: String
    let build: Int
    let pageURL: URL

    var menuTitle: String { "Nuova versione disponibile: \(version) Build \(build)…" }
}

enum HalleyUpdateCheck {
    static let endpoint = URL(string: "https://api.github.com/repos/tiertoast/HalleyMac/releases?per_page=10")!
    static let maximumBytes = 512 * 1024
    static let interval: TimeInterval = 24 * 60 * 60

    /// La release più recente fra quelle pubblicate (bozze escluse) che dichiarano
    /// una build nel titolo o nel nome del DMG. Le pre-release contano: HalleyMac è in Beta.
    static func newest(in json: Data) -> HalleyAvailableUpdate? {
        guard json.count <= maximumBytes,
              let list = try? JSONSerialization.jsonObject(with: json) as? [[String: Any]] else { return nil }
        let candidates: [HalleyAvailableUpdate] = list.compactMap { release in
            guard release["draft"] as? Bool != true,
                  let tag = release["tag_name"] as? String,
                  let page = (release["html_url"] as? String).flatMap(URL.init(string:)), trustedPage(page) else { return nil }
            let names = [release["name"] as? String ?? ""] +
                ((release["assets"] as? [[String: Any]]) ?? []).compactMap { $0["name"] as? String }
            guard let build = names.lazy.compactMap(parseBuild).first,
                  let version = version(fromTag: tag) else { return nil }
            return HalleyAvailableUpdate(version: version, build: build, pageURL: page)
        }
        return candidates.max { isNewer($1, thanVersion: $0.version, build: $0.build) }
    }

    /// «Build 34» nel titolo o «build34» nel nome del DMG.
    static func parseBuild(_ text: String) -> Int? {
        guard let range = text.range(of: #"(?i)build\s?(\d{1,5})"#, options: .regularExpression) else { return nil }
        return Int(text[range].filter(\.isNumber))
    }

    /// «v0.8.1-beta» → «0.8.1». Solo numeri separati da punti.
    static func version(fromTag tag: String) -> String? {
        var core = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        if let dash = core.firstIndex(of: "-") { core = String(core[..<dash]) }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }) else { return nil }
        return core
    }

    static func isNewer(_ update: HalleyAvailableUpdate, thanVersion current: String, build: Int) -> Bool {
        let a = update.version.split(separator: ".").compactMap { Int($0) }
        let b = current.split(separator: ".").compactMap { Int($0) }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return update.build > build
    }

    /// Si apre soltanto la pagina delle release di questo repository.
    static func trustedPage(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "github.com" && url.port == nil && url.user == nil &&
            url.path.hasPrefix("/tiertoast/HalleyMac/releases/") && !url.path.contains("..")
    }

    static func fetch(currentVersion: String, currentBuild: Int,
                      completion: @escaping (HalleyAvailableUpdate?, Bool) -> Void) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: configuration)
        var request = URLRequest(url: endpoint)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("HalleyMac", forHTTPHeaderField: "User-Agent")
        session.dataTask(with: request) { data, response, error in
            defer { session.finishTasksAndInvalidate() }
            guard error == nil, (response as? HTTPURLResponse)?.statusCode == 200,
                  response?.url?.host == endpoint.host, let data else {
                DispatchQueue.main.async { completion(nil, false) }
                return
            }
            let update = newest(in: data).flatMap {
                isNewer($0, thanVersion: currentVersion, build: currentBuild) ? $0 : nil
            }
            DispatchQueue.main.async { completion(update, true) }
        }.resume()
    }
}

extension Notification.Name {
    static let halleyUpdateCheckChanged = Notification.Name("HalleyMac.updateCheckChanged")
}
