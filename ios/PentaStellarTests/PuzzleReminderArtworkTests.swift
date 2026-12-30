import Foundation
import PuzzleCore
import SwiftUI
import UserNotifications
import XCTest
@testable import PentaStellar

final class PuzzleReminderArtworkTests: XCTestCase {
    @MainActor
    func testProgressArtworkRendersActualFiveAndDifficultyThumbnail() throws {
        let families: [PuzzleKind] = [.latinSquare, .maze, .nonogram, .takuzu, .lightUp]
        let marks: [PuzzleProgressMark] = [.solved, .ready, .waiting, .resume, .unavailable]
        let row = PuzzleReminderProgress(isLeague: false, slots: zip(families, marks).enumerated().map {
            .init(id: $0.offset + 1, family: $0.element.0, difficulty: .easy, mark: $0.element.1)
        })
        let renderer = ImageRenderer(content: PuzzleReminderArtwork.card([row]))
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertEqual(image.size.width, PuzzleReminderArtwork.width, accuracy: 1)
        XCTAssertEqual(image.size.height, PuzzleReminderArtwork.rowHeight + 2 * PuzzleReminderArtwork.padding, accuracy: 1)
        let result = try XCTUnwrap(PuzzleReminderArtwork.make([row]))
        defer { try? FileManager.default.removeItem(at: result.file) }
        XCTAssertEqual(result.attachment.identifier, "puzzle-progress")
        XCTAssertNil(PuzzleReminderArtwork.make([]))
    }
}
