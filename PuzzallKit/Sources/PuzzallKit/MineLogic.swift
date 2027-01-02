import Foundation
import PuzzleMechanics

/// Product compatibility adapter. The existing neutral generator, deductions,
/// conflicts and mark outcomes preserve the historical recipe and seed.
enum MineLogic {
    typealias Depth=PuzzleMechanics.MineLogic.Depth
    typealias Board=PuzzleMechanics.MineLogic.Board
    typealias Reason=PuzzleMechanics.MineLogic.Reason
    typealias Deduction=PuzzleMechanics.MineLogic.Deduction
    typealias Step=PuzzleMechanics.MineLogic.Step
    static let open=PuzzleMechanics.MineLogic.open
    static func size(for difficulty:Difficulty)->Int{PuzzleMechanics.MineLogic.size(for:SharedGeneration.band(difficulty))}
    static func depth(for difficulty:Difficulty)->Depth{PuzzleMechanics.MineLogic.depth(for:SharedGeneration.band(difficulty))}
    static func neighbours(_ i:Int,n:Int)->[Int]{PuzzleMechanics.MineLogic.neighbours(i,n:n)}
    static func next(_ board:Board,_ state:[Int],pairs:Bool)->Step?{PuzzleMechanics.MineLogic.next(board,state,pairs:pairs)}
    static func propagate(_ board:Board,_ state:inout [Int],pairs:Bool=true)->Bool{PuzzleMechanics.MineLogic.propagate(board,&state,pairs:pairs)}
    static func startState(_ b:Board)->[Int]{PuzzleMechanics.MineLogic.startState(b)}
    static func solves(_ b:Board,depth:Depth)->Bool{PuzzleMechanics.MineLogic.solves(b,depth:depth)}
    static func tried(_ b:Board,_ st:[Int])->(cell:Int,value:Int)?{PuzzleMechanics.MineLogic.tried(b,st)}
    static func countSolutions(_ b:Board,limit:Int=2)->Int{PuzzleMechanics.MineLogic.countSolutions(b,limit:limit)}
    static func generate(difficulty:Difficulty,seed:UInt64)->Puzzle{
        SharedGeneration.materialize(PuzzleMechanics.MineLogic.generate(difficulty:SharedGeneration.band(difficulty),seed:seed))
    }
    static func isValidSolution(n:Int,_ solution:[Int],layout:[Int])->Bool{
        PuzzleMechanics.MineLogic.isValidSolution(n:n,solution,layout:layout)
    }
    static func board(_ p:Puzzle)->Board {Board(n:p.size,layout:p.layout ?? [])}
    static func conflicts(in p:Puzzle,entries:[Int?])->Set<Int>{
        guard let b=SharedGeneration.neutralBoard(p) else{return []}
        return PuzzleMechanics.MineLogic.conflicts(in:b,entries:entries)
    }
    static func state(_ session:GameSession)->[Int]{
        session.entries.indices.map{i in session.puzzle.layout?[i]==open ? (session.entries[i] ?? -1):0}
    }
}
