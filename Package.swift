// swift-tools-version: 5.9
import PackageDescription

#if os(Linux)
// Linux tests the portable model only; no vault persistence or native app is built.
let package = Package(
    name: "VeraData",
    defaultLocalization: "en",
    products: [.library(name: "VeraDataCore", targets: ["VeraDataCore"])],
    dependencies: [
        .package(url: "https://github.com/apple/swift-crypto.git", exact: "3.12.3"),
    ],
    targets: [
        .target(name: "VeraDataCore",
                dependencies: [.product(name: "Crypto", package: "swift-crypto")],
                exclude: ["ChangeSet.swift", "EvidenceFileStore.swift", "ExportPreset.swift",
                          "StateDifference.swift", "VaultArchive.swift", "VaultFile.swift", "VaultStateStore.swift"],
                resources: [.process("Resources")]),
        .testTarget(name: "VeraDataCoreTests", dependencies: ["VeraDataCore"],
                    exclude: ["ChangeSetTests.swift", "EncryptedVaultTests.swift", "ExportPresetTests.swift"]),
    ]
)
#else
let package = Package(
    name: "VeraData",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "VeraDataCore", targets: ["VeraDataCore"]),
        .executable(name: "VeraData", targets: ["VeraDataApp"]),
        .executable(name: "veradata-cli", targets: ["VeraDataCLI"]),
    ],
    targets: [
        .target(name: "VeraDataCore", resources: [.process("Resources")]),
        .executableTarget(
            name: "VeraDataApp",
            dependencies: ["VeraDataCore"],
            resources: [.copy("Resources/demo.json")]
        ),
        .executableTarget(name: "VeraDataCLI", dependencies: ["VeraDataCore"]),
        .testTarget(name: "VeraDataCoreTests", dependencies: ["VeraDataCore"]),
    ]
)
#endif
