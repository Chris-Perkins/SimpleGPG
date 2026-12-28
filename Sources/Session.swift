import SwiftUI

@Observable @MainActor
final class Session {
    private(set) var keys: [GPGKey] = []
    var recipients: [GPGKey] { keys.filter(\.canEncrypt) }
    var recipient: GPGKey?
    var busy = false
    var error: String?
    var copied: String?
    private var resetCopy: Task<Void, Never>?

    func refresh() async {
        guard !busy else { return }
        do {
            let list = try await Task.detached { try GPG().listKeys() }.value
            guard !Task.isCancelled, !busy else { return }
            update(list)
        } catch {
            if !Task.isCancelled && !busy { self.error = error.localizedDescription }
        }
    }

    private func update(_ list: [GPGKey]) {
        keys = list
        recipient = keys.first { $0.canEncrypt && $0.id == recipient?.id }
    }

    func importKey(_ block: String, then: @escaping (Set<String>) -> Void) {
        perform({ gpg in
            let imported = try gpg.importKey(block)
            return (imported, try gpg.listKeys())
        }) { imported, keys in
            self.update(keys.sorted { imported.contains($0.id) && !imported.contains($1.id) })
            then(imported)
        }
    }

    func removeKey(_ key: GPGKey) {
        perform({ gpg in
            let removal = Result { try gpg.removeKey(key) }
            return (removal, try gpg.listKeys())
        }) { removal, keys in
            self.update(keys)
            if case .failure(let error) = removal { self.error = error.localizedDescription }
        }
    }

    func perform<T>(_ operation: @escaping (GPG) throws -> T, then: @escaping (T) -> Void) {
        guard !busy else { return }
        error = nil
        busy = true
        Task {
            defer { busy = false }
            do {
                let value = try await Task.detached(priority: .userInitiated) {
                    try operation(GPG())
                }.value
                then(value)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func copy(_ text: String, id: String) {
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(text, forType: .string) else {
            error = "Couldn’t copy the text. Select it and press ⌘C."
            return
        }
        copied = id
        resetCopy?.cancel()
        resetCopy = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copied = nil }
        }
    }
}
