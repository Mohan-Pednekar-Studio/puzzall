// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PuzzallKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .tvOS(.v17), .macOS(.v14), .visionOS(.v1)],
    products: [
        .library(name: "PuzzallKit", targets: ["PuzzallKit"])
    ],
    dependencies: [.package(url: "https://github.com/Mohan-Pednekar-Studio/puzzlecore.git", revision: "c21ab1c9ab32df63f1a7a1e0574fb196d45a69d3")],
    targets: [
        .target(name: "PuzzallKit", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")], resources: [.copy("Resources/packs.json"), .copy("Resources/store.json"), .copy("Resources/gamecenter.json")]),
        .testTarget(name: "PuzzallKitTests", dependencies: ["PuzzallKit"])
    ]
)
