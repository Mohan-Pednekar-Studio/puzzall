import PuzzallKit
import SwiftUI

/// Shared Watch/TV native representations of genuine move puzzles. Goal markers are
/// the same information shown to phone players, not the solver's next move.
struct TinyMoveBoard: View {
    let game: GameSession
    let size: CGSize
    let selection: Int?
    let tap: (Int) -> Void
    private var p: Puzzle { game.puzzle }
    private var n: Int { p.size }
    private var legal: [PuzzleMove] { game.legalMoves }
    private func value(_ index: Int) -> Int { game.entries.indices.contains(index) ? game.entries[index] ?? 0 : 0 }
    private func selectable(_ index: Int) -> Bool { legal.contains { $0.from == index } }

    var body: some View {
        Group {
            switch p.kind {
            case .towerOfHanoi: towers
            case .waterJugs: jugs
            case .storehouseSowing: storehouse
            case .slidingTiles: sliding
            case .pegSolitaire, .sowing: square
            default: EmptyView()
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(p.kind.displayName)
    }

    private func actionButton<Content: View>(_ index: Int, label: String, info: String,
                                             enabled: Bool = true, @ViewBuilder content: () -> Content) -> some View {
        Button { tap(index) } label: {
            content()
                .contentShape(Rectangle())
        }
        #if os(tvOS)
        .buttonStyle(TVCellStyle())
        #else
        .buttonStyle(.plain)
        #endif
        .disabled(!enabled || game.completed)
        .accessibilityLabel(label)
        .accessibilityValue(info + (selection == index ? ", Selected" : ""))
        .accessibilityAddTraits(selection == index ? .isSelected : [])
        .accessibilityIdentifier("tiny-move-\(index)")
    }

    private func tileBackground(_ index: Int, goal: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: 7)
            .fill(goal ? Color.yellow.opacity(0.15) : Color.accentColor.opacity(selectable(index) ? 0.22 : 0.08))
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(selection == index ? .cyan : goal ? .yellow : .white.opacity(0.15),
                                  lineWidth: selection == index || goal ? 2 : 1)
            }
    }

    /// The actual empty slot and legal tile origins come from GameSession.
    private var sliding:some View {
        let gap:CGFloat=3, w=max(1,(size.width-CGFloat(n-1)*3)/CGFloat(n)),h=max(1,(size.height-CGFloat(n-1)*3)/CGFloat(n))
        return VStack(spacing:gap) {
            ForEach(0..<n,id:\.self){row in
                HStack(spacing:gap){
                    ForEach(0..<n,id:\.self){column in
                        let i=row*n+column, amount=value(i)
                        actionButton(i,label:amount==0 ? "Empty slot":"Tile \(amount)",info:"Row \(row+1), column \(column+1)",enabled:selectable(i)){
                            ZStack{
                                tileBackground(i,goal:amount != 0 && amount==i+1)
                                if amount != 0 {Text(String(amount)).font(.system(size:min(w,h)*0.45,weight:.bold,design:.rounded))}
                            }.frame(width:w,height:h)
                        }
                    }
                }
            }
        }
    }

    private var square: some View {
        let gap: CGFloat = 3
        let w = max(1, (size.width - CGFloat(n - 1) * gap) / CGFloat(n))
        let h = max(1, (size.height - CGFloat(n - 1) * gap) / CGFloat(n))
        return VStack(spacing: gap) {
            ForEach(0..<n, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<n, id: \.self) { col in
                        let i = row * n + col
                        if p.givens[i] != nil {
                            Color.clear.frame(width: w, height: h).accessibilityHidden(true)
                        } else {
                            squareTile(i, width: w, height: h)
                        }
                    }
                }
            }
        }
    }

    private func squareTile(_ i: Int, width: CGFloat, height: CGFloat) -> some View {
        let amount = value(i)
        let goal = (p.kind == .pegSolitaire && p.solution[i] == 1) || (p.kind == .sowing && i == 0)
        let label = p.kind == .pegSolitaire ? "Hole \(i / n + 1), \(i % n + 1)"
            : goal ? "Store" : "Pit \(i / n + 1), \(i % n + 1)"
        let status = p.kind == .pegSolitaire ? (amount == 1 ? "Peg" : "Empty") + (goal ? ", Goal" : "")
            : "\(amount)"
        return actionButton(i, label: label, info: status, enabled: !(p.kind == .sowing && goal)) {
            ZStack {
                tileBackground(i, goal: goal)
                if p.kind == .pegSolitaire {
                    Circle().strokeBorder(goal ? .yellow : .white.opacity(0.32), lineWidth: 1.5)
                        .padding(5)
                    if amount == 1 {
                        Circle().fill(Color.mint.gradient).padding(6)
                    }
                } else {
                    Text("\(amount)")
                        .font(.system(size: min(width, height) * 0.43, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(goal ? Color.yellow : Color.white)
                }
            }
            .frame(width: width, height: height)
        }
    }

    private var towers: some View {
        let goal = p.layout?.dropFirst(n + 1).first ?? -1
        let w = max(1, (size.width - 8) / 3)
        return HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { peg in
                let discs = (0..<n).filter { value($0) == peg }
                actionButton(peg, label: "Peg \(peg + 1)", info: (peg == goal ? "Goal. " : "") +
                             (discs.isEmpty ? "Empty" : "Discs " + discs.map { String($0 + 1) }.joined(separator: ", "))) {
                    ZStack {
                        tileBackground(peg, goal: peg == goal)
                        Capsule().fill(.white.opacity(0.35)).frame(width: 3).padding(.vertical, 12)
                        VStack(spacing: 3) {
                            Spacer(minLength: 0)
                            ForEach(discs, id: \.self) { disc in
                                Capsule()
                                    .fill(Color(hue: 0.54 + Double(disc) * 0.09, saturation: 0.65, brightness: 0.92).gradient)
                                    .frame(width: max(1, min(w - 6, w * (0.38 + 0.5 * CGFloat(disc + 1) / CGFloat(n)))),
                                           height: max(1, min(maximumDiscHeight, size.height / CGFloat(n + 3))))
                            }
                            Rectangle().fill(peg == goal ? .yellow : .white.opacity(0.55)).frame(width: max(1, w - 5), height: 3)
                            if peg == goal { Image(systemName: "scope").font(.caption2).foregroundStyle(.yellow) }
                            else { Color.clear.frame(height: 12) }
                        }
                        .padding(.bottom, 7)
                    }
                    .frame(width: w, height: size.height)
                }
            }
        }
    }

    private var maximumDiscHeight:CGFloat {
        #if os(tvOS)
        56
        #else
        15
        #endif
    }

    private var jugs: some View {
        let capacities = Array((p.layout ?? []).prefix(3))
        let w = max(1, (size.width - 8) / 3)
        return HStack(spacing: 4) {
            ForEach(0..<capacities.count, id: \.self) { i in
                let capacity = capacities[i], amount = value(i), goal = p.solution[i]
                let fraction = min(1, max(0, CGFloat(amount) / CGFloat(max(1, capacity))))
                actionButton(i, label: "Jug \(i + 1)", info: "\(amount) of \(capacity), target \(goal)") {
                    VStack(spacing: 3) {
                        Text("\(amount)/\(capacity)").font(.caption2.weight(.bold)).monospacedDigit()
                        GeometryReader { proxy in
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 9).fill(Color.cyan.opacity(0.08))
                                Rectangle().fill(Color.cyan.gradient)
                                    .frame(height: proxy.size.height * fraction)
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                                RoundedRectangle(cornerRadius: 9)
                                    .strokeBorder(selection == i ? .cyan : amount == goal ? .mint : .white.opacity(0.45),
                                                  lineWidth: selection == i ? 2 : 1)
                            }
                        }
                        HStack(spacing: 2) {
                            Image(systemName: "scope").foregroundStyle(.yellow)
                            Text("\(goal)").font(.caption.weight(.semibold)).monospacedDigit()
                        }
                        .font(.caption2)
                    }
                    .padding(3)
                    .frame(width: w, height: size.height)
                }
            }
        }
    }

    private var storehouse: some View {
        let pits = n - 1, gap: CGFloat = 3
        let w = max(1, (size.width - CGFloat(n - 1) * gap) / CGFloat(n))
        let h = max(1, (size.height - gap) / 2)
        let store = n + pits
        return HStack(spacing: gap) {
            VStack(spacing: gap) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<pits, id: \.self) { col in
                            let index = row * n + col
                            actionButton(index, label: row == 0 ? "Far pit \(col + 1)" : "Your pit \(col + 1)",
                                         info: "\(value(index)) seeds", enabled: row == 1) {
                                ZStack {
                                    tileBackground(index)
                                    Text("\(value(index))").font(.system(size: min(w,h) * 0.43, weight: .bold, design: .rounded))
                                }.frame(width: w, height: h)
                            }
                        }
                    }
                }
            }
            VStack(spacing: 4) {
                Image(systemName: "tray.2.fill").font(.caption2)
                Text("\(value(store))").font(.headline.monospacedDigit())
            }
            .foregroundStyle(.yellow)
            .frame(width: w, height: size.height)
            .background(.yellow.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.yellow, lineWidth: 1.5))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Storehouse")
            .accessibilityValue("\(value(store)) seeds")
        }
    }
}
