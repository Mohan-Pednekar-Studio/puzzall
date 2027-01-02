import Foundation
import PuzzleMechanics

/// Product presentation adapter for full calibrated Watch practice. The
/// existing TinyPuzzle miniature catalogue/seed format is not changed.
/// A family enters only when its actual full-sized input renderer exists.
public enum WatchQualifiedPractice {
    public enum Surface: Sendable, Equatable { case watch, television }
    public static let families: [TinyPuzzle] = TinyPuzzle.legacyCases
    public static func families(internalPreview:Bool,surface:Surface = .watch)->[TinyPuzzle] {
        let admitted=internalPreview ? PuzzleKind.internalSoloKindsV1: PuzzleKind.releasedKindsV1
        // The same shared renderer can be prepared on multiple surfaces.
        // Sliding Tiles' existing clearance explicitly bars Watch distribution
        // even in internal previews. Do not offer or restore it on Watch.
        return TinyPuzzle.allCases.filter {
            admitted.contains($0.kind) && !(surface == .watch && $0 == .sliding)
        }
    }

    public static func levels(for type: TinyPuzzle,internalPreview:Bool=false,surface:Surface = .watch) -> [Difficulty] {
        guard families(internalPreview:internalPreview,surface:surface).contains(type) else { return [] }
        return CalibratedPuzzleGenerator.availableDifficulties(for:type.kind)
    }

    public static func generate(_ type:TinyPuzzle, band:Difficulty, seed:UInt64,internalPreview:Bool=false,surface:Surface = .watch) -> GameSession? {
        guard levels(for:type,internalPreview:internalPreview,surface:surface).contains(band),
              let puzzle=CalibratedPuzzleGenerator.prepare(kind:type.kind,difficulty:band,seed:seed) else { return nil }
        return GameSession(puzzle:puzzle)
    }

    /// Use the accepted board's actual symbol domain. Mark-grid zero remains
    /// explicit, but is a note rather than a positive mark.
    public static func symbols(for session:GameSession) -> [Int?] {
        let p=session.puzzle
        if p.kind.isMoveBased || p.kind == .maze || p.kind == .shapeFit { return [nil] }
        if [.takuzu,.nonogram,.queens,.lightUp,.loneNumbers,.mineLogic].contains(p.kind) { return [nil,1,0] }
        return [nil] + p.symbols.map(Optional.some)
    }

    /// Actual shared edit reducer; the map paints a complete region in one
    /// undo group. Unlike the legacy five-square Knight miniature, players
    /// can enter any allowed actual number in a calibrated board.
    @discardableResult
    public static func set(_ value:Int?, at index:Int, type:TinyPuzzle, session:inout GameSession,internalPreview:Bool=false) -> Bool {
        guard !type.kind.isMoveBased,type != .maze,type != .shape,
              levels(for:type,internalPreview:internalPreview).contains(session.puzzle.difficulty),
              session.puzzle.kind==type.kind, session.puzzle.calibratedRecipe != nil,
              session.entries.indices.contains(index), symbols(for:session).contains(value) else { return false }
        return type == .map ? session.setRegion(of:index,to:value) : session.set(index,to:value)
    }

    @discardableResult
    public static func tap(_ index:Int,type:TinyPuzzle,session:inout GameSession,internalPreview:Bool=false) -> Bool {
        guard session.entries.indices.contains(index) else { return false }
        let ordered=symbols(for:session)
        guard let i=ordered.firstIndex(of:session.entries[index]) else { return false }
        return set(ordered[(i+1)%ordered.count],at:index,type:type,session:&session,internalPreview:internalPreview)
    }

    /// Strict local restore: identity comes from accepted recipe replay, not
    /// the saved board's claimed solution. No sync, score, wallet or rewards.
    public static func valid(_ session:GameSession,type:TinyPuzzle,internalPreview:Bool=false,surface:Surface = .watch) -> Bool {
        let p=session.puzzle
        guard levels(for:type,internalPreview:internalPreview,surface:surface).contains(p.difficulty),p.kind==type.kind,p.calibratedRecipe != nil,
              (3...16).contains(p.size), session.entries.count==p.cellCount,session.notes.count==p.cellCount,
              p.givens.count==p.cellCount,p.solution.count==p.cellCount,
              session.history.count<=100_000,session.hasValidMazeState,
              session.leagueAttempt == nil,session.dailyDay == nil,session.packLevel == nil,
              session.elapsed.isFinite,session.elapsed >= 0,
              session.history.allSatisfy({ entry in
                  session.entries.indices.contains(entry.cell) && entry.group>0 &&
                    (type.kind.isMoveBased || type == .maze ||
                     (p.givens[entry.cell]==nil && (entry.oldValue.map { p.symbols.contains($0) } ?? true))) &&
                    entry.oldNotes.isSubset(of:Set(p.symbols))
              }),
              zip(session.history,session.history.dropFirst()).allSatisfy({ $0.group <= $1.group }),
              session.notes.allSatisfy({ $0.isSubset(of:Set(p.symbols)) }),
              let replay=CalibratedPuzzleGenerator.replay(kind:p.kind,difficulty:p.difficulty,seed:p.seed),
              replay==p, PuzzleValidator.validate(p).isValid
        else { return false }
        if type.kind.isMoveBased {
            guard validMoves(session) else { return false }
        } else if type == .shape {
            guard TinyShapeFit.validBoard(session) else { return false }
        } else if type != .maze {
            let actual=symbols(for:session)
            guard session.entries.indices.allSatisfy({ i in
                p.givens[i].map { session.entries[i] == $0 } ?? actual.contains(session.entries[i])
            }) else { return false }
        }
        guard let neutral=SharedGeneration.neutralBoard(p) else { return false }
        let edges=Set(session.mazeEdges.map { PuzzleMechanics.MazeEdge($0.from,$0.to) })
        return session.completed == PuzzleMechanics.BoardOutcome.isComplete(in:neutral,entries:session.entries,mazeEdges:edges,movesMade:session.movesMade)
    }

    /// Rebuild each recorded move from the actual starting position through
    /// the same engine legal/result APIs. We never ask the engine to operate
    /// on an unchecked persisted intermediate position.
    private static func validMoves(_ session:GameSession) -> Bool {
        let p=session.puzzle, limit=p.moveLimit
        guard session.history.count<=10_000 else { return false }
        var position=session.entries
        var targets=[[Int?]]()
        var end=session.history.count
        while end>0 {
            let group=session.history[end-1].group
            var start=end-1
            while start>0 && session.history[start-1].group==group { start-=1 }
            let entries=session.history[start..<end]
            guard Set(entries.map(\.cell)).count==entries.count else { return false }
            targets.append(position)
            guard targets.count<=160 else { return false }
            for edit in entries { position[edit.cell]=edit.oldValue }
            end=start
        }
        guard position==p.startEntries,limit.map({targets.count<=$0}) ?? true else { return false }
        for target in targets.reversed() {
            guard MoveRules.legalMoves(in:p,entries:position).contains(where:{
                MoveRules.result(of:$0,in:p,entries:position)==target
            }) else { return false }
            position=target
        }
        return position==session.entries
    }
}
