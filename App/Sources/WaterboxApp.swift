import SwiftUI

@main
struct WaterboxApp: App {
    @StateObject private var store = Store()
    @StateObject private var tunnel = Tunnel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environmentObject(tunnel)
                .accentColor(Theme.accent)
        }
        .onChange(of: phase) { tunnel.sceneChanged($0) }
    }
}
