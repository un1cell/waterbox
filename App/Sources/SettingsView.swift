import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("background") private var background = true
    @AppStorage("socksPort") private var socksPort = 10808
    @AppStorage("httpPort") private var httpPort = 10809

    var body: some View {
        NavigationView {
            Form {
                Section(footer: Text("Keeps the proxy working while you use other apps, by playing silent audio. Uses more battery.")) {
                    Toggle("Run in background", isOn: $background)
                }
                Section(header: Text("Ports"), footer: Text("Changes apply the next time you connect.")) {
                    port("SOCKS5", $socksPort)
                    port("HTTP", $httpPort)
                }
                Section(header: Text("Use with Safari on Wi-Fi")) {
                    Text("Settings → Wi-Fi → ⓘ → Configure Proxy → Manual. Server 127.0.0.1, port \(String(Ports.http)) (SOCKS5 is on port \(String(Ports.socks))). Turn it off again after disconnecting.")
                        .font(.footnote)
                }
                Section {
                    NavigationLink("Open-source licenses") { LicensesView() }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func port(_ title: String, _ value: Binding<Int>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("Port", value: value, formatter: Self.number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }

    private static let number: NumberFormatter = {
        let f = NumberFormatter()
        f.usesGroupingSeparator = false
        return f
    }()
}

private struct LicensesView: View {
    private let text = Bundle.main.url(forResource: "NOTICES", withExtension: "txt")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    var body: some View {
        ScrollView {
            Text(text).font(.caption2.monospaced()).padding()
        }
        .navigationTitle("Licenses")
    }
}
