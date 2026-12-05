import Foundation

/// An uploaded, checksummed application archive from the project's GitHub releases.
public struct AppUpdate: Equatable, Sendable {
    public static let releasesURL = URL(string: "https://api.github.com/repos/iandorsey00/veradata/releases?per_page=100")!
    public static let maximumArchiveSize = 128 * 1024 * 1024

    public let version: String
    public let downloadURL: URL
    public let sha256: String
    public let size: Int

    public static func newerRelease(installed: String, data: Data) throws -> AppUpdate? {
        guard let installedVersion = StableVersion(installed) else { return nil }
        let releases = try JSONDecoder().decode([Release].self, from: data)
        return releases.compactMap { release -> (StableVersion, AppUpdate)? in
            guard !release.draft, !release.prerelease, release.tag_name.hasPrefix("v"),
                  let version = StableVersion(String(release.tag_name.dropFirst())),
                  version > installedVersion else { return nil }
            let name = "VeraData-\(version.text)-macOS.zip"
            let expectedURL = URL(string: "https://github.com/iandorsey00/veradata/releases/download/v\(version.text)/\(name)")!
            guard let asset = release.assets.first(where: { $0.name == name && $0.state == "uploaded" }),
                  asset.browser_download_url == expectedURL, asset.size > 0, asset.size <= maximumArchiveSize,
                  let digest = asset.digest, digest.hasPrefix("sha256:") else { return nil }
            let sha256 = String(digest.dropFirst(7)).lowercased()
            guard sha256.utf8.count == 64,
                  sha256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return nil }
            return (version, AppUpdate(version: version.text, downloadURL: expectedURL, sha256: sha256, size: asset.size))
        }.max { $0.0 < $1.0 }?.1
    }

    private struct Release: Decodable {
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    private struct Asset: Decodable {
        let name: String
        let state: String
        let browser_download_url: URL
        let size: Int
        let digest: String?
    }

    private struct StableVersion: Comparable {
        let components: [Int]
        var text: String { components.map(String.init).joined(separator: ".") }

        init?(_ version: String) {
            let parts = version.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count == 3 else { return nil }
            let numbers = parts.compactMap { part -> Int? in
                guard part.utf8.allSatisfy({ (48...57).contains($0) }),
                      part.count == 1 || part.first != "0" else { return nil }
                return Int(part)
            }
            guard numbers.count == 3 else { return nil }
            components = numbers
        }

        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.components.lexicographicallyPrecedes(rhs.components)
        }
    }
}
