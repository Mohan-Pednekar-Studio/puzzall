// swift-tools-version:6.3
import PackageDescription
import Foundation

let internalPuzzles = ProcessInfo.processInfo.environment["PENTASTELLAR_INTERNAL_PUZZLES"] == "true"

let package = Package(
    name: "PentaStellarWeb",
    dependencies: [
        .package(path: "../PuzzleCore"),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit.git", exact: "0.65.0")
    ],
    targets: [
        .executableTarget(
            name: "PentaStellarWeb",
            dependencies: [.product(name: "PuzzleCore", package: "PuzzleCore"), .product(name: "JavaScriptKit", package: "JavaScriptKit")],
            swiftSettings: [.enableExperimentalFeature("Extern"), .swiftLanguageMode(.v5)] + (internalPuzzles ? [.define("PENTASTELLAR_INTERNAL_PUZZLES")] : []),
            plugins: [.plugin(name: "BridgeJS", package: "JavaScriptKit")]
        )
    ]
)
