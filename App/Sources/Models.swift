import SwiftUI

struct Profile: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var domain = ""
    var publicKey = ""
    var resolvers = "8.8.8.8\n1.1.1.1"
    var discovery = true
    var country = "IR"
    var transport = "auto"
    /// Set for profiles that came from a subscription URL.
    var source: String?

    var title: String { name.isEmpty ? domain : name }
    var isComplete: Bool { !domain.isEmpty && !publicKey.isEmpty }
}

enum ImportError: LocalizedError {
    case unreadable, insecure, server(Int)

    var errorDescription: String? {
        switch self {
        case .unreadable: return "No soar:// profile was found. Copy the whole link or subscription URL."
        case .insecure: return "Subscription URLs must start with https://."
        case .server(let code): return "The subscription server answered with error \(code)."
        }
    }
}

/// Reads the soar:// links made by the Soar server panel: base64url JSON.
enum ProfileLink {
    private struct Envelope: Decodable {
        struct Body: Decodable {
            struct Server: Decodable {
                let domain: String
                let public_key: String
            }
            struct Settings: Decodable {
                let discovery: Bool?
                let country: String?
                let transport: String?
            }
            let name: String?
            let server: Server
            let resolvers: [String]?
            let soarSettings: Settings?
        }
        let schema: String
        let profile: Body
    }

    static func decodeBase64(_ text: String) -> Data? {
        var s = text.filter { !$0.isWhitespace }
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while s.count % 4 != 0 { s += "=" }
        return Data(base64Encoded: s)
    }

    static func parse(_ line: String) -> Profile? {
        let line = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.lowercased().hasPrefix("soar://"),
              let data = decodeBase64(String(line.dropFirst(7))),
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              envelope.schema == "whitedns.profile" else { return nil }
        let body = envelope.profile
        var p = Profile()
        p.name = body.name ?? ""
        p.domain = body.server.domain
        p.publicKey = body.server.public_key
        p.resolvers = (body.resolvers ?? []).joined(separator: "\n")
        p.discovery = body.soarSettings?.discovery ?? true
        p.country = body.soarSettings?.country ?? "IR"
        if let t = body.soarSettings?.transport, ["auto", "on", "only", "off"].contains(t) {
            p.transport = t
        }
        return p
    }

    static func parseAll(_ text: String) -> [Profile] {
        text.split(whereSeparator: \.isNewline).compactMap { parse(String($0)) }
    }

    /// A subscription answers with soar:// lines, plain or base64 encoded.
    static func fetch(_ address: String) async throws -> [Profile] {
        guard let url = URL(string: address), url.scheme?.lowercased() == "https" else {
            throw ImportError.insecure
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue("Waterbox", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw ImportError.server(http.statusCode)
        }
        guard data.count <= 1 << 20, var text = String(data: data, encoding: .utf8) else {
            throw ImportError.unreadable
        }
        if !text.contains("://"), let decoded = decodeBase64(text) {
            text = String(decoding: decoded, as: UTF8.self)
        }
        let profiles = parseAll(text).map { profile -> Profile in
            var p = profile
            p.source = address
            return p
        }
        if profiles.isEmpty { throw ImportError.unreadable }
        return profiles
    }
}

final class Store: ObservableObject {
    @Published var profiles: [Profile] { didSet { save() } }
    @Published var selectedID: UUID? { didSet { save() } }

    private let defaults = UserDefaults.standard

    init() {
        profiles = defaults.data(forKey: "profiles")
            .flatMap { try? JSONDecoder().decode([Profile].self, from: $0) } ?? []
        selectedID = defaults.string(forKey: "selected").flatMap { UUID(uuidString: $0) }
    }

    var selected: Profile? { profiles.first { $0.id == selectedID } ?? profiles.first }

    private func save() {
        defaults.set(try? JSONEncoder().encode(profiles), forKey: "profiles")
        defaults.set(selectedID?.uuidString, forKey: "selected")
    }

    func put(_ profile: Profile) {
        if let i = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[i] = profile
        } else {
            profiles.append(profile)
            if profiles.count == 1 { selectedID = profile.id }
        }
    }

    /// Adds profiles, replacing ones for the same server so ids stay stable.
    func merge(_ incoming: [Profile]) {
        for var p in incoming {
            if let old = profiles.first(where: { $0.domain == p.domain && $0.source == p.source }) {
                p.id = old.id
            }
            put(p)
        }
    }

    @MainActor
    func importText(_ text: String) async throws {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.lowercased().hasPrefix("http") {
            merge(try await ProfileLink.fetch(text))
        } else {
            let found = ProfileLink.parseAll(text)
            if found.isEmpty { throw ImportError.unreadable }
            merge(found)
        }
    }

    @MainActor
    func refreshSubscriptions() async throws {
        for source in Set(profiles.compactMap(\.source)) {
            merge(try await ProfileLink.fetch(source))
        }
    }
}
