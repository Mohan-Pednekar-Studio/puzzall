import Foundation
import PuzzleCore

/// Standalone Linux host proof of the actual shared store. Link against the
/// freshly built engine objects; never use a player save. This is not Apple UI proof.
private enum Failure: Error { case check(String) }

@main
struct WindowedStoreProof {
    @MainActor
    static func main() async throws {
        guard CommandLine.arguments.count == 2 else { throw Failure.check("Expected disposable scratch directory") }
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let dir = root.appendingPathComponent("windowed-store-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: dir) }

        func require(_ result: Bool, _ description: String) throws {
            if !result { throw Failure.check(description) }
        }
        let publicFile = dir.appendingPathComponent("public.json")
        let nativeFile = dir.appendingPathComponent("native.json")
        let old = PublicSoloStore(file: publicFile)
        let windowed = PublicSoloStore(file: nativeFile, windowedPractice: true)
        try require(!old.blocked && !windowed.blocked, "Fresh independent stores")
        let publicStarted = await old.start(kind: .sudoku, difficulty: .beginner)
        let nativeStarted = await windowed.start(kind: .sudoku, difficulty: .beginner)
        try require(publicStarted && nativeStarted, "Actual calibrated puzzle on each host")
        let publicBytes = try Data(contentsOf: publicFile)
        let nativeBytes = try Data(contentsOf: nativeFile)
        let publicRestored = try LocalSoloProgress.restore(publicBytes, namespace: "puzzall.native.solo.v1")
        let nativeRestored = try LocalSoloProgress.restore(nativeBytes, namespace: "puzzall.windowed.practice.v1")
        try require(publicRestored.session == old.session, "Existing public format unchanged")
        try require(nativeRestored.session == windowed.session, "Native isolated format")

        guard let original = windowed.session, let cell = original.entries.indices.first(where: { !original.isGiven($0) }) else {
            throw Failure.check("Actual editable Sudoku cell")
        }
        try require(windowed.perform(.note(cell: cell, value: 1)), "Real accepted note")
        try require(windowed.session?.notes[cell].contains(1) == true, "Real note shown by session")
        let cold = PublicSoloStore(file: nativeFile, windowedPractice: true)
        try require(!cold.blocked && cold.session == windowed.session, "Windowed exact save restores")
        try require(windowed.perform(.undo), "Real accepted undo")
        try require(windowed.session?.notes[cell].isEmpty == true, "Actual note removed")
        let committed = try Data(contentsOf: nativeFile)
        try require(!cold.perform(.undo) && cold.blocked, "Conflicting stale session cannot overwrite latest")
        try require(try Data(contentsOf: nativeFile) == committed, "Last saved exact native bytes preserved")

        let wrongPublic = PublicSoloStore(file: nativeFile)
        let wrongWindowed = PublicSoloStore(file: publicFile, windowedPractice: true)
        try require(wrongPublic.blocked && wrongWindowed.blocked, "Foreign namespace rejected in both directions")
        try require(try Data(contentsOf: nativeFile) == committed && Data(contentsOf: publicFile) == publicBytes, "Neither file silently changed")
        try require(PublicSoloStore(file: publicFile).session == old.session, "Public save still restores unchanged")
        let corruptFile = dir.appendingPathComponent("corrupt.json")
        let corrupt = Data("bad-json".utf8)
        try corrupt.write(to: corruptFile)
        try require(PublicSoloStore(file: corruptFile, windowedPractice: true).blocked, "Windowed corrupt save rejected")
        try require(try Data(contentsOf: corruptFile) == corrupt, "Corrupt data preserved")
        print("PASS: actual calibrated start, note/undo, exact restart restore, stale writer rejection, bidirectional public/native namespace isolation, corrupt bytes preserved.")
    }
}
