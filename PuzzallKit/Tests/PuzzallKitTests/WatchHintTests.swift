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

    private let challenge = WatchChallenge(id: "c", friend: "Ann", title: "t")
    private var hint: WatchHintRequest { WatchHintRequest(id: "h", friend: "Bo", title: "t", puzzle: puzzle) }

    private func loaded() -> WatchWaiting {
        var waiting = WatchWaiting()
        waiting.finish(.waiting([hint], challenges: [challenge]), of: waiting.begin(), cancelled: false)
        return waiting
    }

    func testANewReadClearsChallengesAndNoFailureBringsThemBack() {
        XCTAssertEqual(loaded().challenges, [challenge])
        for reply in [nil, .failed, .gone, .sent, .board(Data())] as [WatchHintReply?] {
            var waiting = loaded()
            let read = waiting.begin()
            XCTAssertTrue(waiting.challenges.isEmpty)
            waiting.finish(reply, of: read, cancelled: false)
            XCTAssertTrue(waiting.challenges.isEmpty)
            XCTAssertEqual(waiting.requests, [hint])
        }
        var waiting = loaded()
        waiting.finish(.waiting([], challenges: [challenge]), of: waiting.begin(), cancelled: true)
        XCTAssertTrue(waiting.challenges.isEmpty)
        waiting.finish(.signedOut, of: waiting.begin(), cancelled: false)
        XCTAssertTrue(waiting.requests.isEmpty)
    }

    func testOnlyTheLatestReadIsTaken() {
        var waiting = WatchWaiting()
        let old = waiting.begin()
        let new = waiting.begin()
        waiting.finish(.waiting([], challenges: [challenge]), of: old, cancelled: false)
        XCTAssertTrue(waiting.challenges.isEmpty)
        waiting.finish(.waiting([], challenges: []), of: new, cancelled: false)
        let dropped = waiting.begin()
        waiting.clearChallenges()
        waiting.finish(.waiting([], challenges: [challenge]), of: dropped, cancelled: false)
        XCTAssertTrue(waiting.challenges.isEmpty)
    }

    func testAnOlderPhonesListAndAnOlderWatchsAskStillRead() {
        var waiting = loaded()
        waiting.finish(.requests([]), of: waiting.begin(), cancelled: false)
        XCTAssertTrue(waiting.requests.isEmpty)
        XCTAssertTrue(waiting.challenges.isEmpty)
        let ask = [WatchHintLink.key: Data(#"{"list":{}}"#.utf8)]
        XCTAssertEqual(WatchHintLink.value(WatchHintAsk.self, in: ask), .list)
        let reply = [WatchHintLink.key: Data(#"{"requests":{"_0":[]}}"#.utf8)]
        XCTAssertEqual(WatchHintLink.value(WatchHintReply.self, in: reply), .requests([]))
    }

    func testOnlyADeliberateCloseSaysSo() {
        let shared = SharedPuzzle(kind: .latinSquare, difficulty: .easy, seed: 7)
        let race = FriendMatch.race(shared, from: "me")
        let help = FriendMatch.help(shared, from: "me", board: [])
        XCTAssertEqual(race.closeNotice(deliberate: true), "Closed a puzzle.")
        XCTAssertEqual(help.closeNotice(deliberate: true), "Closed a puzzle.")
        XCTAssertNil(race.closeNotice(deliberate: false))
        XCTAssertEqual(help.closeNotice(deliberate: false), "Can you give me a hint?")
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
