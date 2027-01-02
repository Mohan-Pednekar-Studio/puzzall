import Foundation
import Observation
import PuzzallKit

/// Owns only one local solo file (public or windowed internal practice).
/// Foreign/corrupt bytes are preserved, never interpreted as a full Dev save.
@MainActor @Observable
final class PublicSoloStore {
    static let namespace = "puzzall.native.solo.v1"
    static let windowedNamespace = "puzzall.windowed.practice.v1"
    static let internalWindowedNamespace = "puzzall.windowed.internal-practice.v1"
    private let storageNamespace: String
    let profile: LocalSoloProgress.CatalogueProfile
    private var progress: LocalSoloProgress?
    private let file: URL?
    private var lastSaved: Data?
    private(set) var blocked = false
    private(set) var busy = false
    private(set) var error: String?
    private(set) var gestureVersion = UUID()
    private var pendingStart: UUID?
    var session: GameSession? { progress?.session }
    var solved: Int { progress?.solved ?? 0 }

    init(file: URL? = nil, windowedPractice: Bool = false,internalPreview:Bool=false) {
        let preview=windowedPractice && internalPreview
        let namespace = preview ? Self.internalWindowedNamespace : windowedPractice ? Self.windowedNamespace : Self.namespace
        profile=preview ? .internalPractice:.released
        self.storageNamespace = namespace
        self.file = file ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent(preview ? "PuzzallInternalWindowedPractice" : windowedPractice ? "PuzzallWindowedPractice" : "PuzzallPublicSolo", isDirectory: true)
            .appendingPathComponent("save-v1.json")
        guard let file = self.file else { blocked = true; error = "Local storage is unavailable."; return }
        do {
            if FileManager.default.fileExists(atPath: file.path) {
                let bytes = try Data(contentsOf: file, options: .mappedIfSafe)
                let restored = try LocalSoloProgress.restore(bytes, namespace: storageNamespace,profile:profile)
                lastSaved = bytes; progress = restored
            } else { progress = try LocalSoloProgress(namespace: storageNamespace,profile:profile) }
        } catch { blocked = true; self.error = "Local progress could not be opened. Its existing file is unchanged." }
    }

    private func commit(_ next: LocalSoloProgress) -> Bool {
        guard !blocked, let file else { return false }
        do {
            let actual: Data? = FileManager.default.fileExists(atPath: file.path) ? try Data(contentsOf: file, options: .mappedIfSafe) : nil
            guard actual == lastSaved else { blocked = true; error = "Local progress changed in another window. Reopen the app."; return false }
            let bytes = try next.encoded()
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: file, options: .atomic)
            lastSaved = bytes; progress = next; error = nil; gestureVersion = UUID()
            return true
        } catch { blocked = true; self.error = "Progress could not be saved. Reopen the app; previous progress was not replaced."; return false }
    }
    func start(kind: PuzzleKind, difficulty: Difficulty) async -> Bool {
        guard !Task.isCancelled, !blocked, !busy, let previous = progress else { return false }
        let token = UUID()
        pendingStart = token; busy = true; error = nil
        defer { if pendingStart == token { pendingStart = nil; busy = false } }
        let seed = UInt64.random(in: UInt64.min...UInt64.max)
        // Calibration can examine many candidates. Do not block UI while generating.
        let worker = Task.detached(priority: .userInitiated) { () -> LocalSoloProgress? in
            guard !Task.isCancelled else { return nil }
            var candidate = previous
            do {
                try candidate.start(kind: kind, difficulty: difficulty, seed: seed)
                return Task.isCancelled ? nil : candidate
            } catch { return nil }
        }
        let next = await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
        guard pendingStart == token, !Task.isCancelled else { return false }
        guard let next else { error = "No puzzle available at this level. Try again."; return false }
        return commit(next)
    }
    /// Invalidate an uncommitted generation; a late result cannot overwrite a
    /// restored or subsequently selected board. The detached CPU work may finish.
    func cancelPendingStart() {
        guard storageNamespace == Self.windowedNamespace || storageNamespace == Self.internalWindowedNamespace else { return }
        pendingStart = nil; busy = false; gestureVersion = UUID()
    }
    @discardableResult func perform(_ action: CanonicalBoardAction) -> Bool {
        guard !blocked, !busy, var next = progress else { return false }
        do { try next.apply(action); return commit(next) }
        catch LocalSoloProgress.Failure.limitReached { self.error = "This puzzle has reached its local save limit."; return false }
        catch { self.error = "That move is unavailable."; return false }
    }
    @discardableResult func restart() -> Bool {
        guard !blocked, !busy, var next = progress else { return false }
        do { try next.restart(); return commit(next) }
        catch { self.error = "Restart unavailable."; return false }
    }
}
