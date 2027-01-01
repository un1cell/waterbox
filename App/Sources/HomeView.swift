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

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    powerButton
                        .padding(.top, 24)
                    Text(headline)
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                    Text(hint)
                        .font(.footnote).foregroundColor(.secondary)
                        .padding(.bottom, 8)

                    profileCard
                    resolversCard
                    if tunnel.isOn {
                        statsCard
                        proxyCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .background(
                LinearGradient(colors: [Color.blue.opacity(0.18), Color.cyan.opacity(0.06), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationTitle("Waterbox")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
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

    private var hint: String {
        if store.selected == nil { return "Tap to add a server" }
        return tunnel.isOn ? "Tap to disconnect" : "Tap to connect"
    }

    private var powerButton: some View {
        let color: Color = state == "connected" ? .green : tunnel.isOn ? .orange : .blue
        return Button(action: connect) {
            ZStack {
                Circle().fill(.regularMaterial)
                Circle().strokeBorder(color.opacity(0.35), lineWidth: 6)
                if state == "connecting" {
                    ProgressView().scaleEffect(1.8)
                } else {
                    Image(systemName: store.selected == nil ? "plus" : "power")
                        .font(.system(size: 52, weight: .medium))
                        .foregroundColor(color)
                }
            }
            .frame(width: 150, height: 150)
            .contentShape(Circle())
        }
        .accessibilityLabel(hint)
    }

    private var resolversCard: some View {
        NavigationLink(destination: ResolversView()) {
            HStack {
                Image(systemName: "network").foregroundColor(.blue)
                Text("Resolvers").foregroundColor(.primary)
                Spacer()
                if tunnel.isOn {
                    Text("\(tunnel.status.resolvers) working").foregroundColor(.secondary)
                }
                Image(systemName: "chevron.right").foregroundColor(.secondary)
            }
            .card()
        }
        .disabled(store.selected == nil)
    }

    private func connect() {
        guard let profile = store.selected else { showProfiles = true; return }
        tunnel.toggle(profile)
    }

    private var profileCard: some View {
        Button { showProfiles = true } label: {
            HStack {
                Image(systemName: "server.rack").foregroundColor(.blue)
                VStack(alignment: .leading) {
                    Text(store.selected?.title ?? "No server yet").foregroundColor(.primary)
                    Text(store.selected?.domain ?? "Paste a soar:// link to begin")
                        .font(.footnote).foregroundColor(.secondary)
                }
                .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(.secondary)
            }
            .card()
        }
        .disabled(tunnel.isOn)
    }

    private var statsCard: some View {
        HStack {
            stat("Download", bytes(tunnel.status.down))
            stat("Upload", bytes(tunnel.status.up))
            stat("Resolvers", "\(tunnel.status.resolvers)")
            stat("Ping", tunnel.status.rtt > 0 ? "\(tunnel.status.rtt) ms" : "—")
        }
        .card()
    }

    private var proxyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Local proxy").font(.headline)
            Text("SOCKS5  127.0.0.1:\(String(Ports.socks))\nHTTP  127.0.0.1:\(String(Ports.http))")
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
            Button {
                if let url = URL(string: "tg://socks?server=127.0.0.1&port=\(Ports.socks)") { openURL(url) }
            } label: {
                Label("Use in Telegram", systemImage: "paperplane")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .binary)
    }
}

private extension View {
    func card() -> some View {
        padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
