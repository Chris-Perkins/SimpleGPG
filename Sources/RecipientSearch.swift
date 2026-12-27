import SwiftUI

struct RecipientSearch: View {
    let session: Session
    let onImport: () -> Void

    @State private var query = ""
    @State private var highlight: String?
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    private var selected: String? { session.recipient?.id }
    private var matches: [GPGKey] { session.recipients.filter { $0.matches(query) } }

    var body: some View {
        let results = matches
        let current = highlight ?? results.first?.id

        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search by name, email, or fingerprint", text: $query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onKeyPress(keys: [.upArrow, .downArrow, .return], phases: [.down, .repeat],
                                action: handleKey)
            }
            .padding(.horizontal, 11).frame(height: 34)
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))

            if results.isEmpty {
                Text("No matching recipients").foregroundStyle(.secondary).frame(height: 52)
            } else {
                ScrollViewReader { scroll in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(results) { key in
                                row(key, highlighted: key.id == current)
                            }
                        }
                    }
                    .frame(height: CGFloat(min(results.count, 5)) * 46)
                    .onChange(of: highlight, initial: true) { _, id in
                        scroll.scrollTo(id ?? results[0].id)
                    }
                }
            }
            Divider()
            Button("Import key…", systemImage: "plus") {
                dismiss()
                onImport()
            }
            .buttonStyle(.borderless).frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10).frame(height: 28)
        }
        .font(.body)
        .padding(10).frame(width: 362)
        .onAppear { highlight = selected; focused = true }
        .onChange(of: query) { highlight = nil }
        .onExitCommand { dismiss() }
    }

    private func row(_ key: GPGKey, highlighted: Bool) -> some View {
        Button { select(key) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(key.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                    Text(key.displayFingerprint.suffix(19))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if selected == key.id {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
                }
            }
            .padding(.horizontal, 11).frame(height: 46)
            .contentShape(Rectangle())
            .background(.tint.opacity(highlighted ? 0.12 : 0),
                        in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .onHover { if $0 { highlight = key.id } }
        .accessibilityAddTraits(selected == key.id ? .isSelected : [])
    }

    private func select(_ key: GPGKey) {
        session.recipient = key
        session.error = nil
        dismiss()
    }

    private func handleKey(_ event: KeyPress) -> KeyPress.Result {
        let results = matches
        guard !results.isEmpty else { return .handled }
        let current = results.firstIndex { $0.id == highlight } ?? 0
        if event.key == .return {
            select(results[current])
        } else {
            let next = current + (event.key == .upArrow ? -1 : 1)
            highlight = results[min(max(0, next), results.count - 1)].id
        }
        return .handled
    }
}
