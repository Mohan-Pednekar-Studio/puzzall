// swift-tools-version:6.3
import PackageDescription
import Foundation

let internalPuzzles = ProcessInfo.processInfo.environment["LOGICOSM_INTERNAL_PUZZLES"] == "true"

let package = Package(
    name: "LogicosmWeb",
    dependencies: [
        .package(path: "../PuzzleCore"),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit.git", exact: "0.65.0")
    ],
    targets: [
        .executableTarget(
            name: "LogicosmWeb",
            dependencies: [.product(name: "PuzzleCore", package: "PuzzleCore"), .product(name: "JavaScriptKit", package: "JavaScriptKit")],
            swiftSettings: [.enableExperimentalFeature("Extern"), .swiftLanguageMode(.v5)] + (internalPuzzles ? [.define("LOGICOSM_INTERNAL_PUZZLES")] : []),
            plugins: [.plugin(name: "BridgeJS", package: "JavaScriptKit")]
        )
    ]
)
