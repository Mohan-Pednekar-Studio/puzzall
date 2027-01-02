import Foundation
import PuzzallKit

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
        let exactBoard = original.puzzle
        try require(windowed.restart(), "Confirmed restart action accepted")
        try require(windowed.session?.puzzle == exactBoard && windowed.session?.notes[cell].isEmpty == true, "Same board, seed, and cleared move state")
        try require(windowed.solved == nativeRestored.solved, "Restart preserves solved total")
        try require(windowed.perform(.note(cell: cell, value: 1)), "Real accepted note after restart")
        try require(try Data(contentsOf: nativeFile) != Data(), "Restart and note durably saved")
        let cold = PublicSoloStore(file: nativeFile, windowedPractice: true)
        try require(!cold.blocked && cold.session == windowed.session, "Windowed exact save restores")
        try require(windowed.perform(.undo), "Real accepted undo")
        try require(windowed.session?.notes[cell].isEmpty == true, "Actual note removed")
        let committed = try Data(contentsOf: nativeFile)
        try require(!cold.perform(.undo) && cold.blocked, "Conflicting stale session cannot overwrite latest")
        try require(try Data(contentsOf: nativeFile) == committed, "Last saved exact native bytes preserved")

        // Cancellation before a generation begins must preserve the previous
        // board, and an explicitly invalidated generation may never commit.
        let cancelled = Task { @MainActor in await windowed.start(kind: .sudoku, difficulty: .beginner) }
        cancelled.cancel()
        let cancelledResult = await cancelled.value
        try require(!cancelledResult && !windowed.busy, "Cancelled generation cannot commit")
        try require(try Data(contentsOf: nativeFile) == committed, "Cancelled generation preserves saved bytes")
        let superseded = Task { @MainActor in await windowed.start(kind: .sudoku, difficulty: .beginner) }
        for _ in 0..<1_000 { if windowed.busy { break }; await Task.yield() }
        try require(windowed.busy, "Generation reached pending state before invalidation")
        windowed.cancelPendingStart()
        superseded.cancel()
        try require(!windowed.busy, "Invalidation releases busy state")
        let afterCancellation = await windowed.start(kind: .sudoku, difficulty: .beginner)
        let current = try Data(contentsOf: nativeFile)
        let supersededResult = await superseded.value
        try require(afterCancellation && !supersededResult, "New generation succeeds; superseded result rejects")
        try require(try Data(contentsOf: nativeFile) == current, "Late superseded result cannot overwrite latest save")

        let wrongPublic = PublicSoloStore(file: nativeFile)
        let wrongWindowed = PublicSoloStore(file: publicFile, windowedPractice: true)
        try require(wrongPublic.blocked && wrongWindowed.blocked, "Foreign namespace rejected in both directions")
        try require(try Data(contentsOf: nativeFile) == current && Data(contentsOf: publicFile) == publicBytes, "Neither file silently changed")
        try require(PublicSoloStore(file: publicFile).session == old.session, "Public save still restores unchanged")
        let corruptFile = dir.appendingPathComponent("corrupt.json")
        let corrupt = Data("bad-json".utf8)
        try corrupt.write(to: corruptFile)
        try require(PublicSoloStore(file: corruptFile, windowedPractice: true).blocked, "Windowed corrupt save rejected")
        try require(try Data(contentsOf: corruptFile) == corrupt, "Corrupt data preserved")
        print("PASS: actual calibrated start, note/undo, same-board restart, cancelled/superseded generation, stale writer rejection, bidirectional public/native namespace isolation, corrupt bytes preserved.")
    }
}
