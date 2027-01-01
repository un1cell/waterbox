import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Edit, paste or import the selected server's resolvers, and see how each does.
struct ResolversView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tunnel: Tunnel
    @State private var text = ""
    @State private var discovery = true
    @State private var loadedID: UUID?
    @State private var importing = false
    @State private var message: String?

    private var profile: Profile? { store.selected }

    private var changed: Bool {
        guard let profile = profile else { return false }
        return text != profile.resolvers || discovery != profile.discovery
    }

    private var paths: [ResolverPath] {
        guard tunnel.runningID == profile?.id else { return [] }
        let order = ["working": 0, "paused": 1, "testing": 2, "noreply": 3]
        return (tunnel.status.paths ?? []).sorted {
            let a = order[$0.state] ?? 4, b = order[$1.state] ?? 4
            if a != b { return a < b }
            if $0.rtt != $1.rtt { return $0.rtt < $1.rtt }
            return $0.id < $1.id
        }
    }

    var body: some View {
        Form {
            Section(header: Text("Your list"), footer: Text(footer)) {
                TextEditor(text: $text)
                    .font(.system(.body, design: .monospaced))
                    .keyboardType(.numbersAndPunctuation)
                    .disableAutocorrection(true)
                    .frame(height: 140)
                Button {
                    add(UIPasteboard.general.string ?? "")
                } label: {
                    Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                }
                Button {
                    importing = true
                } label: {
                    Label("Import Text File", systemImage: "folder")
                }
                Toggle("Find more resolvers", isOn: $discovery)
                if changed {
                    Button(tunnel.isOn ? "Save and Reconnect" : "Save", action: save)
                        .font(.headline)
                }
            }

            Section(header: Text("Status")) {
                if paths.isEmpty {
                    Text("Connect to see which resolvers work.")
                        .foregroundColor(.secondary)
                } else {
                    Button {
                        copyWorking()
                    } label: {
                        Label("Copy Working Resolvers", systemImage: "doc.on.doc")
                    }
                    ForEach(paths) { row($0) }
                }
            }
        }
        .navigationTitle("Resolvers")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText]) { result in
            read(result)
        }
        .alert("Resolvers", isPresented: Binding(
            get: { message != nil }, set: { if !$0 { message = nil } }
        ), actions: {
            Button("OK", role: .cancel) {}
        }, message: {
            Text(message ?? "")
        })
    }

    private var footer: String {
        let base = "One address per line. Port 53 unless you add one."
        return profile?.source == nil ? base : base + " Refreshing the subscription replaces this list."
    }

    private func row(_ path: ResolverPath) -> some View {
        let look: (String, Color) = {
            switch path.state {
            case "working": return ("Working", .green)
            case "paused": return ("Paused", .orange)
            case "noreply": return ("No reply", .red)
            default: return ("Testing", .gray)
            }
        }()
        return HStack {
            Circle().fill(look.1).frame(width: 9, height: 9)
            VStack(alignment: .leading) {
                Text(path.address).font(.system(.subheadline, design: .monospaced))
                Text("\(look.0) · \(path.transport.uppercased()) · \(path.found ? "found by app" : "your list")")
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            if path.rtt > 0 {
                VStack(alignment: .trailing) {
                    Text("\(path.rtt) ms").font(.subheadline.monospacedDigit())
                    Text("\(path.loss)% loss").font(.caption).foregroundColor(.secondary)
                }
            }
        }
    }

    private func load() {
        guard let profile = profile, loadedID != profile.id else { return }
        loadedID = profile.id
        text = profile.resolvers
        discovery = profile.discovery
    }

    private func save() {
        guard var updated = profile else { return }
        updated.resolvers = text
        updated.discovery = discovery
        store.put(updated)
        if tunnel.isOn { tunnel.start(updated) }
    }

    /// Appends the addresses found in `input`, skipping comments and repeats.
    private func add(_ input: String) {
        var seen = Set(text.split(whereSeparator: { $0.isWhitespace || ",;".contains($0) }).map(String.init))
        var added: [String] = []
        for line in input.split(whereSeparator: \.isNewline) {
            let content = line.prefix { $0 != "#" }
            for word in content.split(whereSeparator: { $0.isWhitespace || ",;".contains($0) }) {
                let address = String(word)
                if Self.looksLikeAddress(address), added.count < 500, seen.insert(address).inserted {
                    added.append(address)
                }
            }
        }
        if added.isEmpty {
            message = "No new addresses found."
            return
        }
        let old = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = (old.isEmpty ? added : [old] + added).joined(separator: "\n")
        message = "Added \(added.count). Tap Save to use them."
    }

    /// IPv4 or IPv6, with or without a port.
    private static func looksLikeAddress(_ s: String) -> Bool {
        let v4 = #"^(\d{1,3}\.){3}\d{1,3}(:\d{1,5})?$"#
        let v6 = #"^(\[[0-9a-fA-F:]+\]:\d{1,5}|[0-9a-fA-F]*:[0-9a-fA-F]*:[0-9a-fA-F:]*)$"#
        return s.range(of: v4, options: .regularExpression) != nil
            || s.range(of: v6, options: .regularExpression) != nil
    }

    private func read(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let secured = url.startAccessingSecurityScopedResource()
            defer { if secured { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard data.count <= 1 << 20 else {
                message = "That file is larger than 1 MB."
                return
            }
            add(String(decoding: data, as: UTF8.self))
        } catch {
            message = error.localizedDescription
        }
    }

    private func copyWorking() {
        let working = paths.filter { $0.state == "working" }.map(\.address)
        var seen = Set<String>()
        let unique = working.filter { seen.insert($0).inserted }
        if !unique.isEmpty { UIPasteboard.general.string = unique.joined(separator: "\n") }
        message = unique.isEmpty ? "None are working yet." : "Copied \(unique.count)."
    }
}
