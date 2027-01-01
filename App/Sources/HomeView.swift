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

    private var level: CGFloat {
        switch state {
        case "connected": return 0.66
        case "connecting": return 0.4
        default: return 0.14
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                List {
                    hero
                    Section {
                        serverRow
                        if store.selected != nil { resolversRow }
                    }
                    if tunnel.isOn {
                        Section {
                            stat("Download", bytes(tunnel.status.down))
                            stat("Upload", bytes(tunnel.status.up))
                            stat("Ping", tunnel.status.rtt > 0 ? "\(tunnel.status.rtt) ms" : "—")
                        }
                        Section(footer: Text("SOCKS5 127.0.0.1:\(String(Ports.socks))")) {
                            telegramRow
                        }
                    }
                }
                .listStyle(.insetGrouped)

                connectButton
            }
            .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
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

    private var hero: some View {
        VStack(spacing: 8) {
            Button(action: connect) {
                WaterCube(level: level)
                    .animation(.easeInOut(duration: 0.8), value: level)
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                if state == "connecting" { ProgressView() }
                Text(headline).font(.title3.weight(.bold))
            }
        }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
    }

    private var connectButton: some View {
        Button(action: connect) {
            Text(store.selected == nil ? "Add a Server" : tunnel.isOn ? "Disconnect" : "Connect")
                .font(.headline)
                .foregroundColor(tunnel.isOn ? .red : .white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    tunnel.isOn ? Color(UIColor.secondarySystemGroupedBackground) : Color.accentColor,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func connect() {
        guard let profile = store.selected else { showProfiles = true; return }
        tunnel.toggle(profile)
    }

    private var serverRow: some View {
        Button { showProfiles = true } label: {
            HStack {
                label("Server", "server.rack", .blue)
                Spacer()
                Text(store.selected?.title ?? "None").foregroundColor(.secondary).lineLimit(1)
                chevron
            }
        }
        .disabled(tunnel.isOn)
    }

    private var resolversRow: some View {
        NavigationLink(destination: ResolversView()) {
            HStack {
                label("Resolvers", "network", .purple)
                Spacer()
                if tunnel.isOn {
                    Text("\(tunnel.status.resolvers) working").foregroundColor(.secondary)
                }
            }
        }
    }

    private var telegramRow: some View {
        Button {
            if let url = URL(string: "tg://socks?server=127.0.0.1&port=\(Ports.socks)") { openURL(url) }
        } label: {
            HStack {
                label("Use in Telegram", "paperplane.fill", Color(UIColor.systemTeal))
                Spacer()
                chevron
            }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundColor(Color(UIColor.tertiaryLabel))
    }

    /// A Settings-style row title with a coloured square icon.
    private func label(_ title: String, _ icon: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 29, height: 29)
                .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            Text(title).foregroundColor(.primary)
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).monospacedDigit().foregroundColor(.secondary)
        }
    }

    private func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .binary)
    }
}
