import SwiftUI

@main
struct SimpleGPG: App {
    var body: some Scene {
        Window("SimpleGPG", id: "main") {
            Composer()
        }
        .defaultSize(width: 708, height: 526)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

extension Color {
    static let ink = Color(red: 0.31, green: 0.31, blue: 0.87)
}

extension View {
    func primaryAction() -> some View {
        self.buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.return, modifiers: .command)
    }

    func paper() -> some View {
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        return self.background(Color(nsColor: .textBackgroundColor), in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.primary.opacity(0.1)))
            .shadow(color: .black.opacity(0.035), radius: 5, y: 2)
    }
}

enum Mode: String, CaseIterable {
    case encrypt = "Encrypt", decrypt = "Decrypt"
    var resultTitle: String { self == .encrypt ? "Encrypted" : "Decrypted" }
    var symbol: String { self == .encrypt ? "lock.fill" : "lock.open.fill" }
}

struct Composer: View {
    @State private var session = Session()
    @State private var mode = Mode.encrypt
    @State private var input = ""
    @State private var result: String?
    @State private var panel: KeyPanel?
    @State private var choosingRecipient = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase

    private var keyBlock: Bool { GPG.isKey(input) }
    private var encrypting: Bool { mode == .encrypt }
    private var tint: Color { scheme == .dark ? .indigo : .ink }

    var body: some View {
        VStack(spacing: 0) {
            if result == nil {
                toolbar.padding(.bottom, 19)
            } else {
                Label(mode.resultTitle, systemImage: mode.symbol)
                    .font(.headline).foregroundStyle(.tint).frame(height: 38).padding(.bottom, 19)
            }
            VStack(spacing: 0) {
                if encrypting && !keyBlock {
                    recipientRow
                    Divider()
                }
                editor
                actions
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
            .paper()
        }
        .padding(.horizontal, 22).padding(.bottom, 21).padding(.top, 13)
        .frame(minWidth: 570, minHeight: 390)
        .background(scheme == .dark ? Color(white: 0.12) : Color(red: 0.964, green: 0.966, blue: 0.983))
        .ignoresSafeArea(.container, edges: .top)
        .tint(tint)
        .disabled(session.busy)
        .task(id: phase) {
            if phase == .active && result == nil { await session.refresh() }
        }
        .onChange(of: input) {
            session.error = nil
            if input.drop(while: { $0.isWhitespace }).hasPrefix("-----BEGIN PGP MESSAGE-----") {
                mode = .decrypt
            }
        }
        .sheet(item: $panel, onDismiss: { session.error = nil }) { selection in
            KeySheet(session: session, panel: selection, draft: $input)
                .tint(tint)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 2) {
            ForEach(Mode.allCases, id: \.self) { item in
                Button {
                    guard mode != item else { return }
                    session.error = nil
                    mode = item
                } label: {
                    Label(item.rawValue, systemImage: item.symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(item == mode ? (scheme == .dark ? Color.white : .ink) : .secondary)
                        .frame(width: 112, height: 32)
                        .background {
                            if mode == item {
                                Capsule().fill(scheme == .dark ? Color(white: 0.32) : .white)
                                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == mode ? .isSelected : [])
            }
        }
        .padding(3).background(.primary.opacity(0.06), in: Capsule())
        .frame(maxWidth: .infinity)
        .overlay(alignment: .trailing) {
            Button {
                session.error = nil
                panel = keyBlock ? .pasted : .keys
            } label: {
                Label("Keys", systemImage: "key.horizontal").fontWeight(.medium).padding(.horizontal, 4)
            }
            .controlSize(.large)
            .keyboardShortcut("k")
        }
    }

    private var recipientRow: some View {
        HStack(spacing: 13) {
            Text("To").foregroundStyle(.secondary)
            if result != nil, let recipient = session.recipient {
                Text(recipient.name).lineLimit(1).truncationMode(.middle).fontWeight(.medium)
            } else if session.recipients.isEmpty {
                Button { panel = .recipient } label: {
                    Label("Add recipient", systemImage: "person.badge.plus")
                }
                .buttonStyle(.borderless)
            } else {
                Button {
                    choosingRecipient = true
                } label: {
                    HStack(spacing: 6) {
                        Text(session.recipient?.name ?? "Choose recipient")
                            .lineLimit(1).truncationMode(.middle).fontWeight(.medium)
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }
                    .frame(minWidth: 270, minHeight: 30, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .popover(isPresented: $choosingRecipient, arrowEdge: .bottom) {
                    RecipientSearch(session: session) { panel = .recipient }
                    .tint(tint)
                }
            }
            Spacer(minLength: 0)
            if let key = session.recipient {
                Text(key.fingerprint.suffix(16)).font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary).help("Confirm this fingerprint with your recipient\n" + key.displayFingerprint)
            }
        }
        .font(.system(size: 14))
        .padding(.horizontal, 20).frame(height: 53)
    }

    private var editor: some View {
        ZStack {
            PlainText(text: result.map { .constant($0) } ?? $input,
                      label: result == nil ? "Message" : "Result",
                      mono: result == nil ? (keyBlock || !encrypting) : encrypting,
                      readOnly: result != nil)
                .id(result != nil)
            if result == nil && input.isEmpty && !choosingRecipient {
                VStack(spacing: 6) {
                    if let url = Bundle.main.url(forResource: encrypting ? "Letter" : "LetterOpen", withExtension: "png"),
                       let letter = NSImage(contentsOf: url) {
                        Image(nsImage: letter).resizable().frame(width: 86, height: 86).accessibilityHidden(true)
                    }
                    Text(encrypting ? "Type or paste a message" : "Paste an encrypted message")
                        .font(.system(size: 16, weight: .medium)).foregroundStyle(.secondary)
                }
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var actions: some View {
        HStack(spacing: 14) {
            if result != nil {
                Button("Back", systemImage: "arrow.uturn.backward", action: resetResult)
            }
            if let error = session.error, panel == nil {
                Text(error)
                    .font(.callout).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            } else {
                Spacer(minLength: 0)
                if result != nil && !encrypting {
                    Text("Signatures aren’t verified").font(.caption).foregroundStyle(.secondary)
                } else if result == nil, encrypting, !keyBlock, !input.isEmpty, session.recipient?.hasSecret == false {
                    Text("Only the recipient can decrypt").font(.caption).foregroundStyle(.secondary)
                }
            }
            if session.busy {
                ProgressView().controlSize(.small)
            } else if let result {
                let copied = session.copied == "message"
                Button { session.copy(result, id: "message") } label: {
                    Label(copied ? "Copied" : (encrypting ? "Copy encrypted text" : "Copy message"),
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                        .frame(minWidth: 142)
                }
                .primaryAction()
            } else if keyBlock {
                Button("Import key…", systemImage: "key.horizontal") { panel = .pasted }
                    .primaryAction()
            } else {
                Button(action: transform) {
                    Label(mode.rawValue, systemImage: mode.symbol).frame(minWidth: 100)
                }
                .primaryAction()
                .disabled(input.isEmpty || (encrypting && session.recipient == nil))
            }
        }
        .font(.system(size: 14, weight: .medium))
        .controlSize(.large)
        .frame(minHeight: 30)
    }

    private func transform() {
        let text = input
        let recipient = encrypting ? session.recipient?.id : nil
        guard !encrypting || recipient != nil else { return }
        session.perform({ gpg in
            if let recipient { return try gpg.encrypt(text, to: recipient) }
            return try gpg.decrypt(text)
        }) { result = $0 }
    }

    private func resetResult() {
        result = nil
        session.copied = nil
        session.error = nil
    }
}
