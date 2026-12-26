// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CheKeynoteMCP",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/PsychQuant/che-mcp-kit-swift.git", .upToNextMinor(from: "0.3.0"))
    ],
    targets: [
        .executableTarget(
            name: "CheKeynoteMCP",
            dependencies: [
                .product(name: "CheMCPKit", package: "che-mcp-kit-swift")
            ],
            path: "Sources/CheKeynoteMCP",
            exclude: ["Info.plist", "Entitlements.plist"],
            linkerSettings: [
                // Embed Info.plist into the unbundled CLI binary so TCC can read
                // NSAppleEventsUsageDescription (che-ical-mcp proven pattern —
                // there is no .app bundle to carry it).
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/CheKeynoteMCP/Info.plist",
                ])
            ]
        ),
        .testTarget(
            name: "CheKeynoteMCPTests",
            dependencies: ["CheKeynoteMCP"],
            path: "Tests/CheKeynoteMCPTests"
        ),
    ]
)
