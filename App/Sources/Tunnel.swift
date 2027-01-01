import SwiftUI

struct TunnelStatus: Decodable, Equatable {
    var state = "stopped"
    var up: Int64 = 0
    var down: Int64 = 0
    var resolvers = 0
    var rtt: Int64 = 0
    var paths: [ResolverPath]?
}

struct ResolverPath: Decodable, Identifiable, Equatable {
    let address: String
    let transport: String
    let state: String
    let rtt: Int64
    let loss: Int
    let found: Bool

    var id: String { address + transport }
}

enum Ports {
    static var socks: Int { value("socksPort", 10808) }
    static var http: Int { value("httpPort", 10809) }

    private static func value(_ key: String, _ fallback: Int) -> Int {
        let v = UserDefaults.standard.integer(forKey: key)
        return (1024...65535).contains(v) ? v : fallback
    }
}

final class Tunnel: ObservableObject {
    @Published private(set) var status = TunnelStatus()
    @Published var error: String?

    private var running: Profile?
    private var timer: Timer?
    private let keepAlive = KeepAlive()
    private var wasInBackground = false

    var isOn: Bool { running != nil }
    var runningID: UUID? { running?.id }

    private var keepInBackground: Bool {
        UserDefaults.standard.object(forKey: "background") as? Bool ?? true
    }

    func toggle(_ profile: Profile) {
        if isOn { stop() } else { start(profile) }
    }

    func start(_ profile: Profile) {
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("resolvers-\(profile.id.uuidString)")
        let options: [String: Any] = [
            "zone": profile.domain,
            "key": profile.publicKey,
            "resolvers": profile.resolvers,
            "discovery": profile.discovery,
            "country": profile.country == "GLOBAL" ? "" : profile.country,
            "transport": profile.transport,
            "socksPort": Ports.socks,
            "httpPort": Ports.http,
            "cacheFile": cache.path,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: options),
              let json = String(data: data, encoding: .utf8),
              let argument = strdup(json) else { return }
        defer { free(argument) }

        if let message = WBStart(argument) {
            error = String(cString: message)
            WBFree(message)
            stop()
            return
        }
        running = profile
        if keepInBackground { keepAlive.start() }
        watch()
    }

    /// Refreshes the status once a second while the app is on screen.
    private func watch() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.poll() }
        poll()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        keepAlive.stop()
        running = nil
        WBStop()
        status = TunnelStatus()
    }

    func sceneChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            wasInBackground = true
            timer?.invalidate()
        case .active:
            // Without background mode iOS suspends the app and may drop its sockets.
            if wasInBackground, let profile = running {
                if keepInBackground { watch() } else { start(profile) }
            }
            wasInBackground = false
        default:
            break
        }
    }

    private func poll() {
        guard let raw = WBStatus() else { return }
        defer { WBFree(raw) }
        let data = Data(String(cString: raw).utf8)
        // Publishing redraws the screen, so only do it when something changed.
        if let s = try? JSONDecoder().decode(TunnelStatus.self, from: data), s != status { status = s }
    }
}
