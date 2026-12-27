import Foundation

/// Die öffentliche Web-Adresse von Album: Einladungsseite, geteilte Orte und die Liste angesagter Orte.
/// Solange `ALBUM_WEB_URL` leer ist, gibt es keine. Dann verschickt die App `album://`-Links mit Anleitung
/// und zeigt die mitgelieferte Liste, ohne etwas abzurufen. Einrichtung: `web/README.md`.
enum AlbumWeb {
    static let base: URL? = {
        #if DEBUG
        // Im Test eine Adresse vorgeben, damit die Zeilen zu Hilfe und Datenschutz sichtbar sind.
        let env = ProcessInfo.processInfo.environment
        if env["ALBUM_TEST_STORE"] != nil, let url = base(from: env["ALBUM_DEMO_WEB_URL"]) { return url }
        #endif
        return base(from: Bundle.main.object(forInfoDictionaryKey: "AlbumWebURL") as? String)
    }()
    /// Seite im App Store, erst nach der Veröffentlichung gesetzt.
    static let appStore: URL? = base(from: Bundle.main.object(forInfoDictionaryKey: "AlbumStoreURL") as? String)

    /// Pflichtseiten für den App Store. Ohne Web-Adresse fehlen sie, dann lehnt `QA/check-archive.py` das signierte Archiv ab.
    static let datenschutz = page("datenschutz")
    static let hilfe = page("hilfe")
    static let melden = page("hilfe", fragment: "melden")

    /// Nur eine saubere https-Adresse ohne Anmeldedaten, Abfrage und Anker.
    static func base(from value: String?) -> URL? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty,
              let components = URLComponents(string: value), components.scheme == "https",
              let host = components.host, host.contains("."),
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil else { return nil }
        return components.url
    }

    /// Seite unter der Web-Adresse. Der Inhalt steht im Anker, den der Browser nie an den Server schickt.
    static func page(_ name: String, fragment: String? = nil, base: URL? = AlbumWeb.base) -> URL? {
        guard let base, var components = URLComponents(url: base.appendingPathComponent(name), resolvingAgainstBaseURL: false) else { return nil }
        components.percentEncodedFragment = fragment
        return components.url
    }

    /// Anker eines Links, wenn er genau auf diese Seite zeigt.
    static func fragment(of url: URL, page name: String, base: URL? = AlbumWeb.base) -> String? {
        guard let expected = page(name, base: base).flatMap({ URLComponents(url: $0, resolvingAgainstBaseURL: false) }),
              let found = URLComponents(url: url, resolvingAgainstBaseURL: false),
              found.scheme?.lowercased() == "https", found.host?.lowercased() == expected.host?.lowercased(),
              found.port == expected.port, found.user == nil, found.password == nil, found.query == nil,
              found.path == expected.path || found.path == expected.path + "/" else { return nil }
        return found.percentEncodedFragment
    }
}
