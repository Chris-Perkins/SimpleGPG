import Foundation

func check(_ condition: Bool, line: Int = #line) {
    if !condition {
        print("Smoke test failed at Tests/main.swift:\(line)")
        exit(1)
    }
}

func expectFailure(line: Int = #line, _ operation: () throws -> Void) {
    do { try operation() } catch { return }
    check(false, line: line)
}

func read(_ path: String) throws -> String {
    try String(contentsOfFile: path, encoding: .utf8)
}

func run() throws {
    let environment = ProcessInfo.processInfo.environment
    guard let home = environment["HOME"], home.hasPrefix("/tmp/SimpleGPG-tests."),
          environment["GNUPGHOME"] == home + "/app" else {
        print("Use Tests/smoke.sh to provision a disposable keyring.")
        exit(1)
    }

    let gpg = GPG()
    let text = " \tHéllo, 世界! 🔐\r\n\n  e\u{301}  \t\n"
    if CommandLine.arguments.last == "receive" {
        let reply = try gpg.decrypt(read("reply.asc"))
        check(reply.utf8.elementsEqual(text.utf8))
        return
    }

    try check(gpg.listKeys().isEmpty)
    expectFailure { _ = try gpg.importKey("ordinary text") }
    expectFailure { _ = try gpg.decrypt("ordinary text") }
    let owner = try gpg.importKey(read("private.asc"))
    let contact = try gpg.importKey(read("contact.asc"))
    try check(gpg.importKey(read("contact.asc")) == contact)
    let keys = try gpg.listKeys()
    check(keys.count == 2 && owner.count == 1 && contact.count == 1)
    let alice = owner.first!
    let bob = contact.first!
    check(keys.contains { $0.fingerprint == alice && $0.name.contains("🚲") && $0.hasSecret && $0.canEncrypt })
    check(keys.contains { $0.fingerprint == bob && !$0.hasSecret && $0.canEncrypt })
    check(keys.filter { $0.matches("  bOB ") }.map(\.id) == [bob])
    check(keys.filter { $0.matches("ALICE@EXAMPLE") }.map(\.id) == [alice])
    let grouped = bob.prefix(4) + " " + bob.dropFirst(4)
    check(keys.filter { $0.matches(grouped.lowercased()) }.map(\.id) == [bob])
    check(keys.allSatisfy { $0.matches(" ") && !$0.matches("no such recipient") })

    let copied = try gpg.exportPublicKey(alice)
    check(copied.contains("BEGIN PGP PUBLIC KEY BLOCK") && !copied.contains("PRIVATE KEY"))
    try copied.write(toFile: "public.asc", atomically: true, encoding: .utf8)
    let outgoing = try gpg.encrypt(text, to: bob)
    check(outgoing.hasPrefix("-----BEGIN PGP MESSAGE-----"))
    expectFailure { _ = try gpg.decrypt(outgoing) }
    try outgoing.write(toFile: "outgoing.asc", atomically: true, encoding: .utf8)
    try text.write(toFile: "original.txt", atomically: true, encoding: .utf8)

    let large = text + (0..<10_000).map { _ in UUID().uuidString }.joined(separator: "\n")
    let decrypted = try gpg.decrypt(gpg.encrypt(large, to: alice))
    check(decrypted.utf8.elementsEqual(large.utf8))

    let publicKey = keys.first { $0.id == bob }!
    var staleKey = publicKey
    staleKey.hasSecret = true
    expectFailure { try gpg.removeKey(staleKey) }
    staleKey.fingerprint = String(bob.suffix(16))
    expectFailure { try gpg.removeKey(staleKey) }
    try gpg.removeKey(publicKey)
    try check(gpg.listKeys().map(\.id) == [alice])
    expectFailure { try gpg.removeKey(publicKey) }
    expectFailure { _ = try gpg.encrypt(text, to: bob) }
}

do { try run() } catch {
    print("Smoke test failed. \(error.localizedDescription)")
    exit(1)
}
