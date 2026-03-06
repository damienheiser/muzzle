// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MFWA",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/jpsim/Yams.git", from: "5.1.0"),
    ],
    targets: [
        .executableTarget(
            name: "MFWA",
            dependencies: ["Yams"],
            path: "MFWA"
        ),
        .testTarget(
            name: "MFWATests",
            dependencies: ["MFWA"],
            path: "Tests/MFWATests"
        ),
    ]
)
