import Foundation
import Testing
@testable import VeraDataCore

struct AppUpdateTests {
    private let checksum = String(repeating: "ab", count: 32)

    private func release(_ tag: String, draft: Bool = false, prerelease: Bool = false,
                         asset: Bool = true, digest: String? = nil, size: Int = 500,
                         downloadURL: String? = nil, state: String = "uploaded") -> [String: Any] {
        let version = String(tag.dropFirst())
        let name = "VeraData-\(version)-macOS.zip"
        var archive: [String: Any] = [
            "name": name, "state": state, "size": size,
            "browser_download_url": downloadURL ?? "https://github.com/iandorsey00/veradata/releases/download/\(tag)/\(name)",
        ]
        archive["digest"] = digest ?? "sha256:\(checksum)"
        return ["tag_name": tag, "draft": draft, "prerelease": prerelease, "assets": asset ? [archive] : []]
    }

    @Test func choosesTheHighestNewerStableVersionWithAnArchive() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            release("v0.10.0"), release("v0.9.19"), release("v0.11.2"),
            release("v0.11.0"), release("v0.50.0-rc.1", prerelease: true),
            release("v0.99.0/other"), release("v0.14.0", draft: true),
            release("v0.13.0", prerelease: true), release("v0.12.0", asset: false),
        ])
        let candidate = try AppUpdate.newerRelease(installed: "0.9.9", data: data)
        let update = try #require(candidate)
        #expect(update.version == "0.11.2")
        #expect(update.downloadURL.absoluteString == "https://github.com/iandorsey00/veradata/releases/download/v0.11.2/VeraData-0.11.2-macOS.zip")
        #expect(update.sha256 == checksum)
        #expect(update.size == 500)
        #expect(try AppUpdate.newerRelease(installed: "0.10.0", data: data) == update)
    }

    @Test func suppressesTheUpdateForCurrentOrUnrecognizedVersions() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            release("v0.10.0"), release("v0.9.0"), release("v1.0.0-beta.1"),
            release("v999999999999999999999999.0.0"), release("v1.00.0"), release("1.0.0"),
        ])
        #expect(try AppUpdate.newerRelease(installed: "0.10.0", data: data) == nil)
        #expect(try AppUpdate.newerRelease(installed: "0.12.0", data: data) == nil)
        #expect(try AppUpdate.newerRelease(installed: "development", data: data) == nil)
    }

    @Test func ignoresArchivesWithoutAValidChecksumSizeOrOfficialURL() throws {
        var missingDigest = release("v1.0.0")
        var archives = try #require(missingDigest["assets"] as? [[String: Any]])
        archives[0].removeValue(forKey: "digest")
        missingDigest["assets"] = archives
        let data = try JSONSerialization.data(withJSONObject: [
            missingDigest,
            release("v1.1.0", digest: "sha256:invalid"),
            release("v1.2.0", digest: "md5:\(checksum)"),
            release("v1.3.0", size: 0),
            release("v1.4.0", size: AppUpdate.maximumArchiveSize + 1),
            release("v1.5.0", downloadURL: "https://example.com/VeraData.zip"),
            release("v1.6.0", downloadURL: "https://github.com/other/veradata/releases/download/v1.6.0/VeraData-1.6.0-macOS.zip"),
            release("v1.7.0", state: "new"),
        ])
        #expect(try AppUpdate.newerRelease(installed: "0.12.2", data: data) == nil)
    }
}
