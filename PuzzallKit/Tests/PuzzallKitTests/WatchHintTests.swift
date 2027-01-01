import XCTest
@testable import PuzzallKit

final class WatchHintTests: XCTestCase {
    private let puzzle = TinyPuzzle.latin.generate(seed: 7)

    func testRequestOffersEveryHintWithAShortLabel() {
        let request = WatchHintRequest(id: "m", friend: String(repeating: "a", count: 90), title: "Latin Square", puzzle: puzzle)
        XCTAssertEqual(request.choices.map(\.hint), FriendHint.choices(for: puzzle))
        XCTAssertEqual(request.choices.first?.label, "Row 1")
        XCTAssertEqual(request.friend.count, 40)
    }

    func testMessagesRoundTripAndRefuseJunk() {
        let ask = WatchHintAsk.answer(id: "m", hint: FriendHint(area: .column, index: 1))
        XCTAssertEqual(WatchHintLink.value(WatchHintAsk.self, in: WatchHintLink.message(ask)), ask)
        XCTAssertNil(WatchHintLink.value(WatchHintAsk.self, in: [:]))
        XCTAssertNil(WatchHintLink.value(WatchHintAsk.self, in: [WatchHintLink.key: Data("{}".utf8)]))
        let tooBig = WatchHintReply.board(Data(count: WatchHintLink.maxBytes))
        XCTAssertTrue(WatchHintLink.message(tooBig).isEmpty)
    }
}
