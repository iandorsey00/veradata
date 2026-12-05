import CryptoKit
import Darwin
import Foundation
import MachO
import VeraDataCore

/// Stages a verified release on the same volume as the installed app, then swaps
/// the complete bundles atomically. The previous app is retained for recovery.
struct AppUpdateInstaller: Sendable {
    let installed: URL
    let installedVersion: String
    let staging: URL
    let incoming: URL

    static func checkDestination(_ url: URL, version: String) throws {
        let files = FileManager.default
        guard url.isFileURL, url.pathExtension == "app",
              url.standardizedFileURL == url.resolvingSymlinksInPath().standardizedFileURL,
              Bundle(url: url)?.bundleIdentifier == "com.iandorsey.veradata",
              files.isWritableFile(atPath: url.deletingLastPathComponent().path) else {
            throw DataIssue("Move VeraData to a writable Applications folder before updating.")
        }
        // Read from disk, rather than the running process's cached Bundle info.
        let plist = try Data(contentsOf: url.appendingPathComponent("Contents/Info.plist"))
        guard let info = try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any],
              info["CFBundleIdentifier"] as? String == "com.iandorsey.veradata",
              info["CFBundleShortVersionString"] as? String == version else {
            throw DataIssue("The installed app changed during the update. Reopen VeraData and try again.")
        }
    }

    static func prepare(_ update: AppUpdate, archive: URL, installed: URL, installedVersion: String) throws -> AppUpdateInstaller {
        let files = FileManager.default
        try checkDestination(installed, version: installedVersion)
        let attributes = try files.attributesOfItem(atPath: archive.path)
        guard (attributes[.size] as? NSNumber)?.intValue == update.size else {
            throw DataIssue("The downloaded update has an unexpected size.")
        }
        let bytes = try Data(contentsOf: archive, options: .mappedIfSafe)
        let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        guard digest == update.sha256 else { throw DataIssue("The downloaded update failed its checksum verification.") }

        let staging = installed.deletingLastPathComponent().appendingPathComponent(".VeraData-update-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let incoming = staging.appendingPathComponent("VeraData.app", isDirectory: true)
        do {
            try run("/usr/bin/ditto", ["-x", "-k", archive.path, staging.path],
                    failure: "The update archive could not be extracted.")
            guard incoming.standardizedFileURL == incoming.resolvingSymlinksInPath().standardizedFileURL,
                  let bundle = Bundle(url: incoming),
                  bundle.bundleIdentifier == "com.iandorsey.veradata",
                  bundle.object(forInfoDictionaryKey: "CFBundleExecutable") as? String == "VeraData",
                  bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == update.version,
                  let executable = bundle.executableURL,
                  files.isExecutableFile(atPath: executable.path),
                  files.isExecutableFile(atPath: incoming.appendingPathComponent("Contents/Helpers/veradata").path) else {
                throw DataIssue("The downloaded app does not match the expected VeraData release.")
            }
            #if arch(arm64)
            let architecture = NSNumber(value: CPU_TYPE_ARM64)
            #else
            let architecture = NSNumber(value: CPU_TYPE_X86_64)
            #endif
            guard bundle.executableArchitectures?.contains(architecture) == true else {
                throw DataIssue("This VeraData release does not support the Mac’s current processor architecture.")
            }
            if let minimum = bundle.object(forInfoDictionaryKey: "LSMinimumSystemVersion") as? String {
                let os = ProcessInfo.processInfo.operatingSystemVersion
                let current = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
                guard current.compare(minimum, options: .numeric) != .orderedAscending else {
                    throw DataIssue("This VeraData release requires a newer version of macOS.")
                }
            }
            try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", incoming.path],
                    failure: "The downloaded app failed its code signature verification.")
            return AppUpdateInstaller(installed: installed, installedVersion: installedVersion, staging: staging, incoming: incoming)
        } catch {
            try? files.removeItem(at: staging)
            throw error
        }
    }

    func discard() {
        try? FileManager.default.removeItem(at: staging)
    }

    func installAndRelaunch() throws {
        try Self.checkDestination(installed, version: installedVersion)
        // Launch the system relaunch command from outside the app bundle. It
        // waits for this process to exit, so the vault is never open in two instances.
        let relauncher = Process()
        relauncher.executableURL = URL(fileURLWithPath: "/bin/sh")
        relauncher.currentDirectoryURL = URL(fileURLWithPath: "/")
        relauncher.arguments = ["-c", """
            count=0
            while /bin/kill -0 "$1" 2>/dev/null; do
                [ "$count" -lt 120 ] || exit 1
                /bin/sleep 1
                count=$((count + 1))
            done
            exec /usr/bin/open "$2"
            """, "VeraData-relaunch", String(ProcessInfo.processInfo.processIdentifier), installed.path]
        relauncher.standardInput = FileHandle.nullDevice
        relauncher.standardOutput = FileHandle.nullDevice
        relauncher.standardError = FileHandle.nullDevice
        try relauncher.run()

        // RENAME_SWAP is atomic: a failure leaves the running app in place.
        // The old bundle becomes the backup at incoming and remains untouched.
        let result = installed.path.withCString { current in
            incoming.path.withCString { replacement in
                renameatx_np(AT_FDCWD, current, AT_FDCWD, replacement, UInt32(RENAME_SWAP))
            }
        }
        guard result == 0 else {
            let code = errno
            relauncher.terminate()
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
        }
    }

    private static func run(_ executable: String, _ arguments: [String], failure: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            throw DataIssue(failure)
        }
    }
}
