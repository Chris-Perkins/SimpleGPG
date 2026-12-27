import SwiftUI

enum KeyPanel: Identifiable {
    case keys, recipient, pasted
    var id: Self { self }
}

struct KeySheet: View {
    let session: Session
    let panel: KeyPanel
    @Environment(\.dismiss) private var dismiss
    @Binding var draft: String
    @State private var importing = false
    @State private var armored = ""
    @State private var importedKeys = Set<String>()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(importing ? "Import key" : "Keys").font(.title2.bold())
            if importing {
                Text("Paste a public or private key to add it to your GPG keyring on this Mac.")
                    .foregroundStyle(.secondary)
                PlainText(text: $armored, label: "PGP key", mono: true)
                    .overlay(alignment: .topLeading) {
                        if armored.isEmpty {
                            Text("-----BEGIN PGP … KEY BLOCK-----")
                                .font(.system(size: 13, design: .monospaced)).foregroundStyle(.tertiary)
                                .padding(.horizontal, 20).padding(.top, 18).allowsHitTesting(false)
                        }
                    }
                    .frame(height: 225).paper()
                    .onChange(of: armored) { session.error = nil }
            } else {
                Text("Confirm the fingerprint with your recipient before encrypting.")
                    .foregroundStyle(.secondary)
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(session.keys) { key in
                            if key.id != session.keys.first?.id { Divider() }
                            row(key)
                        }
                    }
                }
                .frame(height: 306).paper()
            }
            if let error = session.error {
                Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if importing {
                    Spacer()
                    if session.busy { ProgressView().controlSize(.small) }
                    Button("Cancel") {
                        armored = ""
                        session.error = nil
                        if panel == .keys && !session.keys.isEmpty { importing = false } else { dismiss() }
                    }
                    .keyboardShortcut(.cancelAction)
                    Button("Import", action: importKey)
                        .primaryAction()
                        .disabled(armored.isEmpty)
                } else {
                    Button("Import key…", systemImage: "plus") {
                        session.error = nil
                        importing = true
                    }
                    Spacer()
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
                }
            }
            .controlSize(.large)
        }
        .padding(24).frame(width: 525)
        .disabled(session.busy)
        .interactiveDismissDisabled(session.busy)
        .onAppear {
            importing = panel != .keys || session.keys.isEmpty
            if panel == .pasted { armored = draft }
        }
    }

    private func row(_ key: GPGKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(key.name).font(.headline).lineLimit(2).truncationMode(.middle)
                if importedKeys.contains(key.id) {
                    Spacer()
                    Label("Imported", systemImage: "checkmark").font(.caption).foregroundStyle(.tint)
                }
            }
            Text(key.displayFingerprint)
                .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
            HStack {
                Text((key.hasSecret ? "Private key" : "Public key") + (key.canEncrypt ? "" : " · Can’t encrypt"))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    session.perform({ try $0.exportPublicKey(key.id) }) {
                        session.copy($0, id: key.id)
                    }
                } label: {
                    Label(session.copied == key.id ? "Copied" : "Copy public key",
                          systemImage: session.copied == key.id ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(17)
    }

    private func importKey() {
        session.importKey(armored) { imported in
            importedKeys = imported
            armored = ""
            importing = false
            if panel == .pasted { draft = "" }
            guard imported.count == 1,
                  let key = session.recipients.first(where: { imported.contains($0.id) }) else { return }
            if panel == .recipient {
                session.recipient = key
                dismiss()
            } else if !key.hasSecret && (panel == .pasted || session.recipient == nil) {
                session.recipient = key
            }
        }
    }
}
