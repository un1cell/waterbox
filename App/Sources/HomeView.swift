import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tunnel: Tunnel
    @Environment(\.openURL) private var openURL
    @State private var showProfiles = false
    @State private var showSettings = false

    private var state: String { tunnel.status.state }

    private var headline: String {
        switch state {
        case "connected": return "Connected"
        case "connecting": return "Connecting…"
        default: return "Not Connected"
        }
    }

    private var hint: String {
        switch state {
        case "connected": return "\(tunnel.status.resolvers) resolvers working"
        case "connecting": return "Looking for a working path"
        default: return store.selected == nil ? "Add a server to start" : "Tap Connect to start"
        }
    }

    private var level: CGFloat {
        switch state {
        case "connected": return 0.66
        case "connecting": return 0.4
        default: return 0.14
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 12) {
                    header
                    hero
                    serverCard
                    if tunnel.isOn {
                        statsCard
                        telegramCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) { connectButton }
            .background(
                LinearGradient(colors: [Theme.backgroundTop, Theme.backgroundBottom],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationTitle("Waterbox")
            .navigationBarHidden(true)
            .sheet(isPresented: $showProfiles) { ProfilesView().environmentObject(store) }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .alert("Can’t Connect", isPresented: Binding(
                get: { tunnel.error != nil }, set: { if !$0 { tunnel.error = nil } }
            ), actions: {
                Button("OK", role: .cancel) {}
            }, message: {
                Text(tunnel.error ?? "")
            })
        }
        .navigationViewStyle(.stack)
    }

    private var header: some View {
        HStack {
            Text("Waterbox")
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.card).shadow(color: Theme.shadow, radius: 8, y: 4))
            }
            .accessibilityLabel("Settings")
        }
        .padding(.top, 12)
    }

    private var hero: some View {
        VStack(spacing: 4) {
            Button(action: connect) {
                WaterCube(level: level)
                    .shadow(color: Theme.hex(0x0A5FD0).opacity(0.22), radius: 12, y: 10)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 8)
            Text(headline)
                .font(.system(.title2, design: .rounded).weight(.bold))
            Text(hint)
                .font(.footnote).foregroundColor(.secondary)
        }
        .padding(.bottom, 4)
        .animation(.easeInOut(duration: 0.9), value: state)
    }

    private var connectButton: some View {
        let title = store.selected == nil ? "Add a Server" : tunnel.isOn ? "Disconnect" : "Connect"
        return Button(action: connect) {
            Text(title)
                .font(.headline)
                .foregroundColor(tunnel.isOn ? Theme.accent : .white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background {
                    if tunnel.isOn {
                        Capsule().fill(Theme.card)
                    } else {
                        Capsule().fill(LinearGradient(colors: [Theme.hex(0x21B2FB), Theme.hex(0x0A6FF0)],
                                                      startPoint: .top, endPoint: .bottom))
                    }
                }
                .shadow(color: Theme.hex(0x0A7CF5).opacity(0.28), radius: 10, y: 6)
        }
        .frame(maxWidth: 440)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private func connect() {
        guard let profile = store.selected else { showProfiles = true; return }
        tunnel.toggle(profile)
    }

    private var serverCard: some View {
        VStack(spacing: 0) {
            Button { showProfiles = true } label: {
                CardRow(icon: "server.rack",
                        title: store.selected?.title ?? "No server yet",
                        subtitle: store.selected?.domain ?? "Import a soar:// link")
            }
            .disabled(tunnel.isOn)
            if store.selected != nil {
                Divider().padding(.leading, 48)
                NavigationLink(destination: ResolversView()) {
                    CardRow(icon: "network", title: "Resolvers", subtitle: "Paste, import and test",
                            value: tunnel.isOn ? "\(tunnel.status.resolvers) working" : "")
                }
            }
        }
        .card()
    }

    private var statsCard: some View {
        HStack {
            stat("Download", bytes(tunnel.status.down))
            stat("Upload", bytes(tunnel.status.up))
            stat("Ping", tunnel.status.rtt > 0 ? "\(tunnel.status.rtt) ms" : "—")
        }
        .padding(.vertical, 12)
        .card()
    }

    private var telegramCard: some View {
        Button {
            if let url = URL(string: "tg://socks?server=127.0.0.1&port=\(Ports.socks)") { openURL(url) }
        } label: {
            CardRow(icon: "paperplane.fill", title: "Use in Telegram",
                    subtitle: "SOCKS5 127.0.0.1:\(Ports.socks)")
        }
        .card()
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.body.weight(.semibold).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .binary)
    }
}
