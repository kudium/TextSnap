// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TextSnap",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "TextSnap", targets: ["TextSnap"])],
    targets: [
        .target(name: "TextSnapCore"),
        .executableTarget(name: "TextSnap", dependencies: ["TextSnapCore"]),
        .testTarget(name: "TextSnapCoreTests", dependencies: ["TextSnapCore"]),
    ],
    swiftLanguageModes: [.v5]
)
