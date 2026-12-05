import Foundation

/// Local, immutable copies. By keeping files after unlinking marks, revision restore can still open them.
public struct EvidenceFileStore {
    public static let maxBytes = EvidenceDocument.maxBytes
    public let directory: URL
    private let stateStore: VaultStateStore

    public init(vaultURL: URL, archive: VaultArchive? = nil) {
        directory = vaultURL.deletingLastPathComponent().appendingPathComponent(vaultURL.lastPathComponent + ".evidence")
        stateStore = VaultStateStore(vaultURL: vaultURL, archive: archive)
    }

    public init(vaultURL: URL, encrypted: EncryptedVault?) {
        self.init(vaultURL: vaultURL, archive: encrypted)
    }

    public static func readInput(_ url: URL) throws -> Data {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let bytes = try file.read(upToCount: maxBytes + 1) ?? Data()
        guard !bytes.isEmpty, bytes.count <= maxBytes else { throw DataIssue("Choose a file up to 25 MiB.") }
        return bytes
    }

    public static func document(for bytes: Data, name: String, kind: EvidenceDocument.Kind) -> EvidenceDocument {
        EvidenceDocument.document(for: bytes, name: name, kind: kind)
    }

    public func save(_ bytes: Data, for document: EvidenceDocument) throws {
        guard !VaultArchive.isArchiveURL(stateStore.vaultURL) else {
            throw DataIssue("Save the evidence and mark together in the vault.")
        }
        let location = try path(for: document)
        guard document.matches(bytes) else {
            throw DataIssue("The evidence file does not match the reviewed document.")
        }
        if (try? read(document)) != nil { return }
        try stateStore.write(bytes, to: location)
    }

    public func contains(_ document: EvidenceDocument) -> Bool {
        if stateStore.archive != nil { return document.isValid }
        if VaultArchive.isArchiveURL(stateStore.vaultURL) { return false }
        guard let location = try? path(for: document),
              let attributes = try? location.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        else { return false }
        return attributes.isRegularFile == true && attributes.isSymbolicLink != true
    }

    public func read(_ document: EvidenceDocument) throws -> Data {
        if let archive = stateStore.archive {
            guard let bytes = try archive.contents().documents[document.digest], document.matches(bytes) else {
                throw DataIssue("The local copy of this evidence is missing or damaged.")
            }
            return bytes
        }
        guard contains(document) else { throw DataIssue("The local copy of this evidence is missing.") }
        let bytes = try Self.readInput(path(for: document))
        guard document.matches(bytes) else {
            throw DataIssue("The local evidence file changed. Attach the document again to review it.")
        }
        return bytes
    }

    private func path(for document: EvidenceDocument) throws -> URL {
        guard document.isValid else { throw DataIssue("Invalid evidence document.") }
        return directory.appendingPathComponent(document.digest)
    }
}
