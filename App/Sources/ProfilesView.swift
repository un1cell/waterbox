import SwiftUI
import UIKit

struct ProfilesView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var message: String?
    @State private var busy = false

    var body: some View {
        NavigationView {
            List {
                Section {
                    Button {
                        run { try await store.importText(UIPasteboard.general.string ?? "") }
                    } label: {
                        Label("Import from Clipboard", systemImage: "doc.on.clipboard")
                    }
                    NavigationLink(destination: EditProfileView(profile: Profile())) {
                        Label("Add Manually", systemImage: "plus")
                    }
                    if store.profiles.contains(where: { $0.source != nil }) {
                        Button {
                            run { try await store.refreshSubscriptions() }
                        } label: {
                            Label("Refresh Subscriptions", systemImage: "arrow.clockwise")
                        }
                    }
                } footer: {
                    Text("Copy a soar:// link or a subscription URL from your Soar panel, then import it.")
                }
                .disabled(busy)

                if !store.profiles.isEmpty {
                    Section(header: Text("Servers")) {
                        ForEach(store.profiles) { profile in
                            row(profile)
                        }
                        .onDelete { store.profiles.remove(atOffsets: $0) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Servers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .alert("Import", isPresented: Binding(
                get: { message != nil }, set: { if !$0 { message = nil } }
            ), actions: {
                Button("OK", role: .cancel) {}
            }, message: {
                Text(message ?? "")
            })
        }
        .navigationViewStyle(.stack)
    }

    private func row(_ profile: Profile) -> some View {
        HStack {
            Button {
                store.selectedID = profile.id
            } label: {
                HStack {
                    Image(systemName: "checkmark")
                        .opacity(store.selected?.id == profile.id ? 1 : 0)
                    VStack(alignment: .leading) {
                        Text(profile.title).foregroundColor(.primary)
                        Text(profile.domain).font(.footnote).foregroundColor(.secondary)
                    }
                    Spacer()
                }
            }
            .buttonStyle(.borderless)
            NavigationLink(destination: EditProfileView(profile: profile)) { EmptyView() }
                .frame(width: 24)
        }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task { @MainActor in
            do {
                try await work()
                message = "Done."
            } catch {
                message = error.localizedDescription
            }
            busy = false
        }
    }
}

struct EditProfileView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var profile: Profile

    var body: some View {
        Form {
            Section(header: Text("Server")) {
                TextField("Name", text: $profile.name)
                plain("Tunnel domain", $profile.domain)
                plain("Public key", $profile.publicKey)
            }
            Section(header: Text("Resolvers"), footer: Text("One address per line. Port 53 unless you add one.")) {
                TextEditor(text: $profile.resolvers)
                    .font(.system(.body, design: .monospaced))
                    .keyboardType(.numbersAndPunctuation)
                    .frame(minHeight: 90)
            }
            Section(header: Text("Network")) {
                Toggle("Find more resolvers", isOn: $profile.discovery)
                Picker("Country", selection: $profile.country) {
                    Text("Iran").tag("IR")
                    Text("China").tag("CN")
                    Text("Russia").tag("RU")
                    Text("Other").tag("GLOBAL")
                }
                Picker("DNS over TCP", selection: $profile.transport) {
                    Text("Automatic").tag("auto")
                    Text("Also").tag("on")
                    Text("Only").tag("only")
                    Text("Never").tag("off")
                }
            }
        }
        .navigationTitle(profile.title.isEmpty ? "New Server" : profile.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    store.put(profile)
                    dismiss()
                }
                .disabled(!profile.isComplete)
            }
        }
    }

    private func plain(_ title: String, _ text: Binding<String>) -> some View {
        TextField(title, text: text)
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
    }
}
