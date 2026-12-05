#if canImport(CryptoKit)
import CryptoKit
#elseif os(Linux)
import Crypto
#endif
import Foundation

/// Fractional bounds measured from the top left of the displayed, rotated page.
public struct EvidenceRegion: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    var isValid: Bool {
        x >= 0 && y >= 0 && width > 0 && height > 0 && x + width <= 1 && y + height <= 1
    }
}

public struct EvidenceDocument: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case pdf, image }

    static let maxBytes = 25 * 1024 * 1024

    public let digest: String
    public let name: String
    public let kind: Kind

    var isValid: Bool {
        EvidenceDigest.isValid(digest) && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func document(for bytes: Data, name: String, kind: Kind) -> Self {
        Self(digest: EvidenceDigest.hash(bytes), name: name, kind: kind)
    }

    func matches(_ bytes: Data) -> Bool {
        !bytes.isEmpty && bytes.count <= Self.maxBytes && EvidenceDigest.hash(bytes) == digest
    }
}

/// A single marked area can support several fields. Each field has its own reviewed value fingerprint.
public struct EvidenceMark: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let document: EvidenceDocument
    public let page: Int
    public let region: EvidenceRegion
    public let checkedAt: Date
    public let fields: [String: String]

    public init(id: UUID = UUID(), document: EvidenceDocument, page: Int, region: EvidenceRegion,
                record: Record, keys: Set<String>, checkedAt: Date = Date()) throws {
        self.id = id
        self.document = document
        self.page = page
        self.region = region
        self.checkedAt = checkedAt
        var fields: [String: String] = [:]
        for key in keys {
            guard let digest = try Self.fingerprint(in: record, key: key) else {
                throw DataIssue("Choose fields with a stored value.")
            }
            fields[key] = digest
        }
        self.fields = fields
        try validate()
    }

    public func matches(_ key: String, in record: Record) -> Bool {
        guard let checked = fields[key] else { return false }
        return (try? Self.fingerprint(in: record, key: key)) == checked
    }

    public static func reviewValue(in record: Record, key: String) -> JSONValue? {
        if key == "formatted", let lines = record.renderedMailingLines { return .string(lines) }
        return record.fields[key]
    }

    public static func canCheck(_ value: JSONValue?) -> Bool {
        guard let value, value != .null else { return false }
        if let text = value.string { return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let list = value.array { return !list.isEmpty }
        if let object = value.object { return !object.isEmpty }
        return true
    }

    private static func fingerprint(in record: Record, key: String) throws -> String? {
        let value = reviewValue(in: record, key: key)
        guard let value, canCheck(value) else { return nil }
        return EvidenceDigest.hash(try value.data())
    }

    func validate() throws {
        guard document.isValid, page >= 0, document.kind == .pdf || page == 0, region.isValid,
              checkedAt.timeIntervalSinceReferenceDate.isFinite, !fields.isEmpty,
              fields.allSatisfy({ !$0.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                  EvidenceDigest.isValid($0.value) }) else {
            throw DataIssue("Invalid evidence mark.")
        }
    }
}

enum EvidenceDigest {
    static func hash(_ bytes: Data) -> String {
        SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }

    static func isValid(_ digest: String) -> Bool { digest.wholeMatch(of: #/[0-9a-f]{64}/#) != nil }
}
