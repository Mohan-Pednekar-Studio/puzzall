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

    func testOnlyAnOpenRaceFromSomeoneElseIsAChallenge() throws {
        let shared = SharedPuzzle(kind: .latinSquare, difficulty: .easy, seed: 7)
        var race = FriendMatch.race(shared, from: "them")
        XCTAssertTrue(race.isChallenge(for: "me"))
        XCTAssertFalse(race.isChallenge(for: "them"))
        try race.record(.init(seconds: 30, solved: true), by: "me")
        XCTAssertFalse(race.isChallenge(for: "me"))
        XCTAssertFalse(FriendMatch.help(shared, from: "them", board: []).isChallenge(for: "me"))
    }

    func testChallengeRowsRepeatNoMatchAndStayFew() {
        let many = (0..<9).flatMap { n in
            [WatchChallenge(id: "\(n)", friend: String(repeating: "a", count: 90), title: "t"),
             WatchChallenge(id: "\(n)", friend: "again", title: "t")]
        }
        let rows = WatchChallenge.rows(many)
        XCTAssertEqual(rows.map(\.id), ["0", "1", "2", "3", "4"])
        XCTAssertEqual(rows.first?.friend.count, 40)
        let reply = WatchHintReply.waiting([], challenges: rows)
        XCTAssertEqual(WatchHintLink.value(WatchHintReply.self, in: WatchHintLink.message(reply)), reply)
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
