import Foundation
import Darwin

struct GPGKey: Identifiable {
    var id: String { fingerprint }
    var fingerprint: String
    var name: String
    var hasSecret: Bool
    let canEncrypt: Bool

    var displayFingerprint: String {
        let code = Array(fingerprint)
        return stride(from: 0, to: code.count, by: 4)
            .map { String(code[$0..<min($0+4, code.count)]) }
            .joined(separator: " ")
    }

    func matches(_ query: String) -> Bool {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if term.isEmpty || name.localizedStandardContains(term) { return true }
        let hex = term.filter { !$0.isWhitespace }
        return fingerprint.localizedCaseInsensitiveContains(hex)
    }
}

struct GPG {
    private let textLimit = 32 * 1024 * 1024

    func listKeys() throws -> [GPGKey] {
        let result = try run(["--with-colons", "--with-secret", "--list-keys"],
                             failure: "GnuPG couldn't read your keys.")
        var keys: [GPGKey] = []
        for line in result.text.split(separator: "\n") {
            let fields = line.split(separator: ":", omittingEmptySubsequences: false)
            guard fields.count > 9 else { continue }
            let i = keys.count - 1
            let secret = fields.count > 14 && !fields[14].isEmpty && fields[14] != "#"
            switch fields[0] {
            case "pub" where fields.count > 11:
                let usable = !["i", "r", "e", "d"].contains(fields[1])
                let encrypt = usable && fields[11].contains("E") && !fields[11].contains("D")
                keys.append(GPGKey(fingerprint: "", name: "", hasSecret: secret, canEncrypt: encrypt))
            case "fpr" where i >= 0 && keys[i].fingerprint.isEmpty:
                keys[i].fingerprint = String(fields[9])
            case "uid" where i >= 0 && keys[i].name.isEmpty && fields[1] != "r":
                keys[i].name = String(fields[9])
                    .replacingOccurrences(of: #"\x3a"#, with: ":")
                    .replacingOccurrences(of: #"\x5c"#, with: #"\"#)
            case "sub" where i >= 0 && secret:
                keys[i].hasSecret = true
            default: break
            }
        }
        for i in keys.indices where keys[i].name.isEmpty {
            keys[i].name = keys[i].fingerprint
        }
        return keys.filter { validFingerprint($0.fingerprint) }.sorted { $0.hasSecret && !$1.hasSecret }
    }

    static func isKey(_ text: String) -> Bool {
        let start = text.drop(while: { $0.isWhitespace })
        return start.hasPrefix("-----BEGIN PGP PRIVATE KEY BLOCK-----")
            || start.hasPrefix("-----BEGIN PGP PUBLIC KEY BLOCK-----")
    }

    func importKey(_ armored: String) throws -> Set<String> {
        let key = armored.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isKey(key), key.hasSuffix("-----END PGP PUBLIC KEY BLOCK-----") ||
              key.hasSuffix("-----END PGP PRIVATE KEY BLOCK-----") else {
            throw Failure("Paste a complete PGP public or private key block.")
        }
        let error = "GnuPG couldn't import the key. Check the entire key block and any passphrase."
        let result = try run(["--import"], input: key + "\n", failure: error)
        let imported = Set(result.events.filter { $0.first == "IMPORT_OK" && $0.count >= 3 }
            .map { String($0[2]) }.filter(validFingerprint))
        guard !imported.isEmpty, !result.has("IMPORT_PROBLEM") else { throw Failure(error) }
        return imported
    }

    func removeKey(_ key: GPGKey) throws {
        guard validFingerprint(key.id),
              let current = try listKeys().first(where: { $0.id == key.id }),
              current.name == key.name, current.hasSecret == key.hasSecret else {
            throw Failure("The key has changed. Check the key list before trying again.")
        }
        let command = key.hasSecret ? "--delete-secret-and-public-keys" : "--delete-keys"
        _ = try run([command, key.id], failure: "GnuPG couldn’t finish removing the key. Check the updated key list.")
    }

    func exportPublicKey(_ fingerprint: String) throws -> String {
        let error = "GnuPG couldn't export this public key."
        guard validFingerprint(fingerprint) else { throw Failure(error) }
        let result = try run(["--armor", "--export", fingerprint], failure: error)
        guard result.text.hasPrefix("-----BEGIN PGP PUBLIC KEY BLOCK-----") else { throw Failure(error) }
        return result.text
    }

    func encrypt(_ text: String, to fingerprint: String) throws -> String {
        guard validFingerprint(fingerprint) else { throw Failure("Choose a recipient key.") }
        guard !text.isEmpty, !text.utf8.contains(0) else { throw Failure("Enter a text message.") }
        guard text.utf8.count <= textLimit else { throw Failure("Messages can be up to 32 MiB.") }

        let error = "GnuPG couldn't encrypt the message. Check that the recipient key is valid."
        let result = try run(["--armor", "--trust-model", "always", "--recipient", fingerprint,
                              "--encrypt"], input: text, failure: error)
        guard result.has("END_ENCRYPTION"), result.text.hasPrefix("-----BEGIN PGP MESSAGE-----")
        else { throw Failure(error) }
        return result.text
    }

    func decrypt(_ armored: String) throws -> String {
        let message = armored.trimmingCharacters(in: .whitespacesAndNewlines)
        guard message.hasPrefix("-----BEGIN PGP MESSAGE-----"),
              message.hasSuffix("-----END PGP MESSAGE-----") else {
            throw Failure("Paste a complete encrypted PGP message.")
        }
        let error = "GnuPG couldn't decrypt this message. Check the message and your passphrase."

        let result = try run(["--max-output", String(textLimit), "--skip-verify", "--decrypt"],
                             input: message + "\n", failure: error)
        let aead = result.events.contains {
            $0.first == "DECRYPTION_INFO" && $0.count >= 4 && (Int($0[3]) ?? 0) > 0
        }
        guard result.has("DECRYPTION_OKAY"), result.has("GOODMDC") || aead,
              !result.has("BADMDC"), !result.has("DECRYPTION_FAILED"),
              result.events.filter({ $0.first == "PLAINTEXT" }).count == 1 else {
            throw Failure("GnuPG couldn't confirm the integrity of a single encrypted message.")
        }
        return result.text
    }

    private func validFingerprint(_ value: String) -> Bool {
        [40, 64].contains(value.utf8.count) && value.allSatisfy { $0.isASCII && $0.isHexDigit }
    }

    private struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    private struct Result {
        let text: String
        let events: [[Substring]]
        func has(_ event: Substring) -> Bool { events.contains { $0.first == event } }
    }

    private final class Reader: @unchecked Sendable {
        let pipe = Pipe()
        private(set) var data: Data?

        func drain(_ group: DispatchGroup) {
            DispatchQueue.global().async(group: group) {
                let handle = self.pipe.fileHandleForReading
                defer { try? handle.close() }
                do { self.data = try handle.readToEnd() ?? Data() }
                catch { self.data = nil }
            }
        }
    }

    private func run(_ arguments: [String], input: String = "", failure: String) throws -> Result {
        let paths = ["/usr/local/bin/gpg", "/opt/homebrew/bin/gpg", "/usr/local/MacGPG2/bin/gpg",
                     "/opt/local/bin/gpg", "/usr/bin/gpg"]
        guard let path = paths.first(where: FileManager.default.isExecutableFile(atPath:)) else {
            throw Failure("Install GnuPG using GPG Suite or Homebrew, then try again.")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["--no-options", "--batch", "--no-tty", "--pinentry-mode", "ask",
                             "--disable-dirmngr", "--no-auto-key-locate", "--no-auto-key-retrieve",
                             "--no-auto-key-import", "--status-fd", "2", "--logger-file", "/dev/null"]
                            + arguments
        let source = Pipe(), output = Reader(), status = Reader()
        process.standardInput = source
        process.standardOutput = output.pipe
        process.standardError = status.pipe
        let writer = source.fileHandleForWriting

        guard fcntl(writer.fileDescriptor, F_SETNOSIGPIPE, 1) != -1 else { throw Failure(failure) }
        do { try process.run() }
        catch { throw Failure("GnuPG couldn't start. Check your GnuPG installation.") }

        let group = DispatchGroup()
        output.drain(group)
        status.drain(group)
        let wrote = (try? writer.write(contentsOf: Data(input.utf8))) != nil
        try? writer.close()
        process.waitUntilExit()
        group.wait()

        guard let data = output.data, let info = status.data else { throw Failure(failure) }
        let events = String(decoding: info, as: UTF8.self).split(separator: "\n")
            .filter { $0.hasPrefix("[GNUPG:] ") }
            .map { $0.dropFirst(9).split(separator: " ") }
        guard wrote, process.terminationReason == .exit, process.terminationStatus == 0 else {
            if events.contains(where: { $0.first == "NO_SECKEY" }) {
                throw Failure("No matching private key. Import the private key for this message.")
            }
            throw Failure(failure)
        }
        guard let text = String(data: data, encoding: .utf8), !data.contains(0) else {
            throw Failure("SimpleGPG can only open UTF-8 text messages.")
        }
        return Result(text: text, events: events)
    }
}
