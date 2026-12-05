import Foundation
import Testing
@testable import VeraDataCore

struct CustomCategoryTests {
    @Test func categoriesRoundTripWithoutBecomingRecordFields() throws {
        let record = Record(id: "travel", kind: .custom, label: "Rail pass",
                            fields: ["Reference": .string("123")], category: "Travel")
        let other = Record(id: "other", kind: .custom, label: "Miscellaneous")
        let vault = Vault(profiles: [Profile(id: "personal", name: "Personal", records: [record, other])])

        #expect(try Vault(data: vault.data()) == vault)
        #expect(try Vault(data: vault.recordsBackupData()) == vault)
        #expect(record.json.object?["category"] == .string("Travel"))
        #expect(other.json.object?["category"] == nil)
        #expect(record.fields["category"] == nil)
        #expect(record.subtitle == "Travel")

        let transfer = try MobileTransfer(vault: vault, selection: ["personal": ["travel"]])
        #expect(try MobileTransfer(data: transfer.data()).profiles[0].records == [record])
        let results = RetrievalIndex(records: [record, other]).search("Travel")
        #expect(results.contains { $0.record?.id == record.id })
        #expect(!results.contains { $0.record?.id == other.id })
    }

    @Test func customCategoriesAreGroupedAndNamedWithinEachProfile() {
        let passport = Record(id: "passport", kind: .custom, label: "Passport", category: "Travel")
        let rail = Record(id: "rail", kind: .custom, label: "Rail pass", category: "travel")
        let insurance = Record(id: "insurance", kind: .custom, label: "Insurance", category: "Finance")
        let contact = Record(id: "contact", kind: .contact, label: "Friend")
        let other = Record(id: "other", kind: .custom, label: "Other")
        let profile = Profile(name: "Personal", records: [other, passport, contact, rail, insurance])

        #expect(profile.customCategories == ["Finance", "Travel"])
        #expect(profile.recordGroups.map(\.kind) == [.contact, .custom, .custom, .custom])
        #expect(profile.recordGroups.map { $0.records.map(\.id) } == [
            ["contact"], ["insurance"], ["passport", "rail"], ["other"],
        ])
        #expect(Set(profile.recordGroups.map(\.id)).count == 4)
        #expect(Profile(name: "Work").customCategories.isEmpty)
    }

    @Test func categoriesAreValidatedAndCanBeRemoved() throws {
        for category in ["", "   ", " Travel "] {
            let record = Record(kind: .custom, label: "Pass", category: category)
            #expect(throws: DataIssue.self) { try record.validate() }
        }
        #expect(throws: DataIssue.self) {
            try Record(kind: .contact, label: "Friend", category: "Travel").validate()
        }
        var record = Record(kind: .custom, label: "Pass", category: "Travel")
        var object = record.json.object!
        object["category"] = .number(try JSONNumber("1"))
        #expect(throws: DataIssue.self) { try Vault.decodeRecord(.object(object), at: "Record") }

        record.category = nil
        try record.validate()
        #expect(record.json.object?["category"] == nil)
    }

    @Test func categorizedImportsPreserveMetadataWhenIDsConflict() throws {
        let record = Record(id: "pass", kind: .custom, label: "Rail pass",
                            fields: ["Reference": .string("123")], category: "Travel")
        let original = Vault(profiles: [Profile(name: "Incoming", records: [record])])
        let imported = try RecordImport(data: original.recordsBackupData())
        let destination = Profile(name: "Destination", records: [
            Record(id: "pass", kind: .custom, label: "Other record"),
        ])
        let review = RecordImportReview(source: imported.profiles[0], destination: destination)
        let result = try review.applying(["pass": .add])
        #expect(result.records.count == 2)
        #expect(result.records[1].category == "Travel")
        #expect(result.records[1].id != "pass")
    }

    // Revision storage and its diff are part of the native-only vault persistence suite.
    #if !os(Linux)
    @Test func categoryOnlyEditAppearsInRevisionDifference() throws {
        var record = Record(id: "pass", kind: .custom, label: "Rail pass", category: "Travel")
        var vault = Vault(profiles: [Profile(id: "personal", name: "Personal", records: [record])])
        let before = VaultState(vaultData: try vault.data(), presets: [:])
        record.category = "Finance"
        vault.profiles[0].records[0] = record
        let after = VaultState(vaultData: try vault.data(), presets: [:])
        let difference = StateDifference(before: before, after: after)
        let entry = try #require(difference.entries.first)
        #expect(entry.fields == ["@category"])
        #expect(entry.before?.object?["@category"] == .string("Travel"))
        #expect(entry.after?.object?["@category"] == .string("Finance"))
    }
    #endif
}
