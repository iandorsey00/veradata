import Foundation
import Testing
@testable import VeraDataCore

struct PortableModelTests {
    @Test func evidenceFingerprintMatchesPublishedSHA256Vector() {
        let bytes = Data("abc".utf8)
        let document = EvidenceDocument.document(for: bytes, name: "Fictional.pdf", kind: .pdf)
        #expect(document.digest == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        #expect(document.matches(bytes))
        #expect(!document.matches(Data("edited".utf8)))
    }

    @Test func verificationMetadataRoundTripsButIsNotTransferred() throws {
        let value = JSONValue.string("Fictional\nrecord")
        let candidate = try FieldVerification(value: value, original: "Fictional  record",
                                              checkedAt: Date(timeIntervalSinceReferenceDate: 123))
        let verification = try #require(candidate)
        #expect(verification.matches(value))
        #expect(!verification.matches(.string("Fictional record")))
        #expect(try FieldVerification(value: value, original: "fictional record") == nil)
        var record = Record(id: "sample", kind: .custom, label: "Fictional record", fields: ["description": value])
        record.verifications["description"] = verification
        let vault = Vault(profiles: [Profile(id: "demo", name: "Fictional", records: [record])])
        let bytes = try vault.data()
        #expect(try Vault(data: bytes) == vault)
        #expect(try Vault(data: bytes).data() == bytes)
        let transfer = try MobileTransfer(vault: vault, selection: ["demo": ["sample"]])
        #expect(transfer.profiles[0].records[0].verifications.isEmpty)
        #expect(!String(decoding: try transfer.data(), as: UTF8.self).contains("verifications"))
    }

    @Test func boundedImportReaderRejectsOversizedSyntheticFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("fictional.json")
        try Data(repeating: 32, count: JSONValue.maxBytes + 1).write(to: url)
        #expect(throws: DataIssue("JSON exceeds the 16 MiB limit.")) { try RecordImport.read(url) }
    }
}
