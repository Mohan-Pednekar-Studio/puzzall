// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PuzzallKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .tvOS(.v17), .macOS(.v14), .visionOS(.v1)],
    products: [
        .library(name: "PuzzallKit", targets: ["PuzzallKit"])
    ],
    dependencies: [.package(url: "https://github.com/Mohan-Pednekar-Studio/puzzlecore.git", revision: "8a336c405527f547eb068cfd2cfa4239c3dac1e8")],
    targets: [
        .target(name: "PuzzallKit", dependencies: [.product(name: "PuzzleMechanics", package: "puzzlecore")], resources: [.copy("Resources/packs.json"), .copy("Resources/store.json"), .copy("Resources/gamecenter.json")]),
        .testTarget(name: "PuzzallKitTests", dependencies: ["PuzzallKit"])
    ]
)
