import Foundation

/// Decides which copied links may be fetched automatically to build a preview.
///
/// Fetching a URL is not always harmless: it can consume a one-time link, trigger an action, or
/// reach a device on the local network. This policy refuses the recognisable cases. It lowers
/// the risk; it cannot recognise a one-time link that carries no hint of being one.
public enum LinkPreviewPolicy {
    private static let localSuffixes = [".local", ".internal", ".lan", ".home", ".localdomain"]

    /// Path words that suggest the link performs an action or belongs to an account flow.
    /// Matched as whole words (see `hints`), so "/authors/" is not mistaken for "auth".
    private static let actionWords = [
        "unsubscribe", "confirm", "verify", "activate", "reset", "magic", "login", "logout", "signin",
        "signout", "auth", "oauth", "token", "invite", "delete", "remove", "cancel", "approve",
        "accept", "decline", "callback", "authenticate", "authorize", "authorization", "verification",
        "confirmation", "activation",
    ]

    /// Query parameter names that suggest the link carries a credential.
    private static let secretWords = [
        "token", "code", "key", "secret", "signature", "sig", "auth", "password", "otp", "session",
        "ticket", "nonce", "pwd", "passwd", "pass", "passcode", "jwt", "credential", "credentials",
    ]

    /// Words that say nothing alone, and join the ones above in names written without a break:
    /// "resetpassword", "verifyemail", "accesstoken", "apikey".
    private static let companionWords = [
        "email", "mail", "account", "password", "user", "link", "access", "api", "id", "request", "new", "my",
    ]

    /// Hosts whose links are the credential themselves: whoever has the address is let in.
    private static let capabilityHosts = ["hooks.slack.com", "chat.whatsapp.com"]

    /// - Parameter allowLocalHosts: relaxes only the host and port rules; for testing against a
    ///   server on this machine.
    public static func shouldFetch(_ url: URL, allowLocalHosts: Bool = false) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = components.host?.lowercased(), !host.isEmpty,
              components.user == nil, components.password == nil,
              !capabilityHosts.contains(host)
        else { return false }

        if !allowLocalHosts {
            guard isPublicHostName(host) else { return false }
            if let port = components.port, port != 80, port != 443 { return false }
        }

        guard !hints(at: actionWords, in: components.path) else { return false }
        return !(components.queryItems ?? []).contains { hints(at: secretWords + actionWords, in: $0.name) }
    }

    /// Whether the text holds one of the words: alone, in camel case ("resetToken"), or run
    /// together with others ("resetpassword"). Only whole names are taken apart, so "presets" is
    /// not mistaken for "reset".
    private static func hints(at suspects: [String], in text: String) -> Bool {
        words(in: text).contains { word in
            let whole = word.lowercased()
            return suspects.contains(whole)
                || camelCaseParts(of: word).contains(where: suspects.contains)
                || isJoined(whole[...], of: suspects)
        }
    }

    /// Whether the word is nothing but known words in a row, a suspicious one among them.
    private static func isJoined(_ word: Substring, of suspects: [String], sawSuspect: Bool = false) -> Bool {
        guard !word.isEmpty else { return sawSuspect }
        // Longer than any such name: a slug or an identifier.
        guard word.count <= 40 else { return false }
        return suspects.contains { word.hasPrefix($0) && isJoined(word.dropFirst($0.count), of: suspects, sawSuspect: true) }
            || companionWords.contains {
                word.hasPrefix($0) && isJoined(word.dropFirst($0.count), of: suspects, sawSuspect: sawSuspect)
            }
    }

    /// "resetToken" → ["reset", "token"], "APIKey" → ["api", "key"].
    private static func camelCaseParts(of word: String) -> [String] {
        let letters = Array(word)
        var parts: [String] = []
        var current = ""
        for (index, letter) in letters.enumerated() {
            let followsLower = index > 0 && !letters[index - 1].isUppercase
            let startsWord = index + 1 < letters.count && letters[index + 1].isLowercase
            if letter.isUppercase, !current.isEmpty, followsLower || startsWord {
                parts.append(current)
                current = ""
            }
            current += letter.lowercased()
        }
        return parts + (current.isEmpty ? [] : [current])
    }

    /// A dotted name that is neither an IP address nor a local-network name.
    private static func isPublicHostName(_ host: String) -> Bool {
        guard host != "localhost", host.contains("."), !host.contains(":") else { return false }
        guard !localSuffixes.contains(where: host.hasSuffix) else { return false }
        // All-numeric labels mean an IPv4 address.
        return !host.split(separator: ".").allSatisfy { $0.allSatisfy(\.isNumber) }
    }

    /// Splits on anything that is not a letter or digit: "reset-password" → ["reset", "password"].
    private static func words(in string: String) -> [String] {
        string.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
    }

    /// How the app names itself to the sites it fetches previews from.
    public static func userAgent(appVersion: String?) -> String {
        "Mozilla/5.0 (Macintosh) AraNotch" + (appVersion.map { "/\($0)" } ?? "") + " link-preview"
    }
}
