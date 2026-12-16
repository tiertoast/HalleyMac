import Foundation

// Avviso di nuova versione: legge l'elenco delle release pubbliche su GitHub e
// confronta versione e build con l'app installata. Non scarica e non installa
// nulla. La richiesta non porta cookie, credenziali né dati di HalleyMac o di
// Halley; come ogni sito, GitHub vede l'indirizzo IP di chi si collega.
struct HalleyAvailableUpdate: Equatable {
    let version: String
    let build: Int
    let tag: String

    /// Sempre e solo la pagina della release, costruita dal tag già validato.
    var pageURL: URL { URL(string: "https://github.com/tiertoast/HalleyMac/releases/tag/" + tag)! }
    var menuTitle: String { "Nuova versione disponibile: \(version) Build \(build)…" }
}

enum HalleyUpdateCheckResult: Equatable {
    case unreachable          // rete, stato HTTP diverso da 200, redirect, limite di GitHub
    case invalidResponse      // 200 ma contenuto che non è un elenco di release
    case upToDate
    case available(HalleyAvailableUpdate)
}

enum HalleyUpdateCheck {
    static let endpoint = URL(string: "https://api.github.com/repos/tiertoast/HalleyMac/releases?per_page=20")!
    static let maximumBytes = 512 * 1024
    static let interval: TimeInterval = 24 * 60 * 60

    /// nil se la risposta non è un elenco JSON di release; altrimenti la release
    /// pubblicata più recente con versione e build leggibili (le pre-release contano:
    /// HalleyMac è in Beta e ogni build esce come pre-release).
    static func newest(in json: Data) -> HalleyAvailableUpdate?? {
        guard json.count <= maximumBytes,
              let list = try? JSONSerialization.jsonObject(with: json) as? [[String: Any]] else { return nil }
        let candidates: [HalleyAvailableUpdate] = list.compactMap { release in
            guard release["draft"] as? Bool == false,
                  let tag = release["tag_name"] as? String, validTag(tag),
                  let version = version(fromTag: tag),
                  let build = build(title: release["name"] as? String,
                                    assets: ((release["assets"] as? [[String: Any]]) ?? []).compactMap { $0["name"] as? String })
            else { return nil }
            return HalleyAvailableUpdate(version: version, build: build, tag: tag)
        }
        return .some(candidates.max { isNewer($1, thanVersion: $0.version, build: $0.build) })
    }

    /// Build dal titolo («… Build 34 …») e/o dal DMG («HalleyMac-0.8.1-beta-build34-universal.dmg»).
    /// Se entrambi ci sono e non coincidono, la release viene ignorata.
    static func build(title: String?, assets: [String]) -> Int? {
        let fromTitle = title.flatMap { match(#"(?:^|[\s·—–-])Build (\d{1,4})(?:$|[\s·—–,])"#, in: $0) }
        let fromAssets = Set(assets.compactMap {
            match(#"^HalleyMac-\d+(?:\.\d+){0,3}(?:-[a-z]+)?-build(\d{1,4})(?:-[a-z0-9]+)?\.dmg$"#, in: $0)
        })
        guard fromAssets.count <= 1 else { return nil }
        switch (fromTitle, fromAssets.first) {
        case let (t?, a?): return t == a ? t : nil
        case let (t?, nil): return t
        case let (nil, a?): return a
        default: return nil
        }
    }

    private static func match(_ pattern: String, in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return Int(text[r])
    }

    /// «v0.8.1-beta» e simili: lettere, cifre, punti e trattini, niente altro.
    static func validTag(_ tag: String) -> Bool {
        tag.range(of: #"^v?\d{1,4}(\.\d{1,4}){0,3}(-[A-Za-z0-9.-]{1,40})?$"#, options: .regularExpression) != nil
    }

    /// «v0.8.1-beta» → «0.8.1». Ogni componente al massimo di 4 cifre.
    static func version(fromTag tag: String) -> String? {
        guard validTag(tag) else { return nil }
        var core = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        if let dash = core.firstIndex(of: "-") { core = String(core[..<dash]) }
        return core
    }

    static func isNewer(_ update: HalleyAvailableUpdate, thanVersion current: String, build: Int) -> Bool {
        let a = update.version.split(separator: ".").map { Int($0) }
        let b = current.split(separator: ".").map { Int($0) }
        guard !a.contains(nil), !b.contains(nil) else { return false }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i]! : 0, y = i < b.count ? b[i]! : 0
            if x != y { return x > y }
        }
        return update.build > build
    }

    /// Si apre soltanto la pagina di una release di questo repository.
    static func trustedPage(_ url: URL) -> Bool {
        guard url.scheme == "https", url.host == "github.com", url.port == nil, url.user == nil,
              url.password == nil, url.query == nil, url.fragment == nil else { return false }
        let prefix = "/tiertoast/HalleyMac/releases/tag/"
        return url.path.hasPrefix(prefix) && validTag(String(url.path.dropFirst(prefix.count)))
    }

    static func evaluate(status: Int?, data: Data?, currentVersion: String, currentBuild: Int) -> HalleyUpdateCheckResult {
        guard status == 200, let data else { return .unreachable }
        guard let parsed = newest(in: data) else { return .invalidResponse }
        guard let update = parsed, isNewer(update, thanVersion: currentVersion, build: currentBuild) else { return .upToDate }
        return .available(update)
    }

    static func fetch(currentVersion: String, currentBuild: Int,
                      completion: @escaping (HalleyUpdateCheckResult) -> Void) -> URLSessionTask {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        var request = URLRequest(url: endpoint)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("HalleyMac", forHTTPHeaderField: "User-Agent")
        let task = session.dataTask(with: request) { data, response, error in
            defer { session.finishTasksAndInvalidate() }
            let http = response as? HTTPURLResponse
            let tooLarge = (http?.expectedContentLength ?? 0) > Int64(maximumBytes) || (data?.count ?? 0) > maximumBytes
            let result: HalleyUpdateCheckResult = error != nil || http?.url?.host != endpoint.host || tooLarge
                ? (tooLarge && error == nil ? .invalidResponse : .unreachable)
                : evaluate(status: http?.statusCode, data: data, currentVersion: currentVersion, currentBuild: currentBuild)
            DispatchQueue.main.async { completion(result) }
        }
        task.resume()
        return task
    }

    /// Nessun reindirizzamento: la richiesta successiva non parte affatto.
    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
        // Mai credenziali: nessuna risposta a richieste di autenticazione.
        func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
                completionHandler(.performDefaultHandling, nil)
            } else {
                completionHandler(.cancelAuthenticationChallenge, nil)
            }
        }
    }
}

/// Data dell'ultimo controllo e ultima novità trovata, nelle preferenze dell'app.
enum HalleyUpdateMemory {
    static let lastAttemptKey = "HalleyMac.updateLastAttempt"
    static let lastFoundKey = "HalleyMac.updateLastFoundTag"

    static func isDue(lastAttempt: Date?, now: Date) -> Bool {
        guard let lastAttempt else { return true }
        // Un orologio spostato indietro non deve bloccare i controlli per sempre.
        return now.timeIntervalSince(lastAttempt) >= HalleyUpdateCheck.interval || lastAttempt > now.addingTimeInterval(60)
    }

    static var lastAttempt: Date? {
        get { UserDefaults.standard.object(forKey: lastAttemptKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastAttemptKey) }
    }

    static func remember(_ update: HalleyAvailableUpdate?, defaults: UserDefaults = .standard) {
        guard let update else { defaults.removeObject(forKey: lastFoundKey); return }
        defaults.set(["tag": update.tag, "version": update.version, "build": update.build], forKey: lastFoundKey)
    }

    /// L'avviso salvato, solo se ancora valido e più recente dell'app installata.
    static func lastFound(currentVersion: String, currentBuild: Int, defaults: UserDefaults = .standard) -> HalleyAvailableUpdate? {
        guard let saved = defaults.dictionary(forKey: lastFoundKey),
              let tag = saved["tag"] as? String, HalleyUpdateCheck.validTag(tag),
              let version = saved["version"] as? String, HalleyUpdateCheck.version(fromTag: tag) == version,
              let build = saved["build"] as? Int, (1...9999).contains(build) else { return nil }
        let update = HalleyAvailableUpdate(version: version, build: build, tag: tag)
        return HalleyUpdateCheck.isNewer(update, thanVersion: currentVersion, build: currentBuild) ? update : nil
    }
}

extension Notification.Name {
    static let halleyUpdateCheckChanged = Notification.Name("HalleyMac.updateCheckChanged")
}
