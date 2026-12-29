import Foundation
import PuzzleCore
import SwiftUI
import UIKit
import UserNotifications

/// Render only the known public-facing puzzle names/marks. No seeds, boards,
/// account identifiers or wallet data enter the OS-owned attachment.
@MainActor
enum PuzzleReminderArtwork {
    static let width: CGFloat = 360
    static let rowHeight: CGFloat = 112
    static let padding: CGFloat = 12
    static let emblemSize: CGFloat = 48

    static func make(_ rows: [PuzzleReminderProgress]) -> (attachment: UNNotificationAttachment, file: URL)? {
        guard !rows.isEmpty, rows.count <= 2,
              rows.allSatisfy({ !$0.slots.isEmpty && $0.slots.count <= 6 && $0.next != nil }) else { return nil }
        let renderer = ImageRenderer(content: card(rows))
        renderer.scale = 2
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("reminder-" + UUID().uuidString + ".png")
        do {
            try png.write(to: file, options: .atomic)
            let height = rowHeight * CGFloat(rows.count) + 2 * padding
            let clip = CGRect(x: padding / width, y: padding / height,
                              width: emblemSize / width, height: emblemSize / height)
            // Apple's compact notification can crop the first difficulty emblem;
            // the expanded notification uses the full progress artwork.
            let attachment = try UNNotificationAttachment(identifier: "puzzle-progress", url: file,
                options: [UNNotificationAttachmentOptionsThumbnailClippingRectKey: CGRectCreateDictionaryRepresentation(clip)])
            return (attachment, file)
        } catch {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
    }

    static func card(_ rows: [PuzzleReminderProgress]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.isLeague) { row in
                PuzzleReminderArtworkRow(row: row)
                    .frame(height: rowHeight, alignment: .top)
            }
        }
        .padding(padding)
        .frame(width: width)
        .background(Color(red: 0.065, green: 0.045, blue: 0.17))
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .medium)
    }

    private struct PuzzleReminderArtworkRow: View {
        let row: PuzzleReminderProgress
        var body: some View {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    if let difficulty = row.next?.difficulty {
                        LevelBody(level: difficulty, size: PuzzleReminderArtwork.emblemSize, glow: 0.65)
                    } else {
                        LeagueBody(league: .singularity, size: PuzzleReminderArtwork.emblemSize, glow: 0.65)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.title).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.75))
                        Text(row.nextText ?? "").font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 4)
                    Text("\(row.solved)/\(row.slots.count)")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.85))
                }
                HStack(spacing: 8) {
                    ForEach(row.slots) { slot in
                        PuzzleProgressGlyph(family: slot.family, mark: slot.mark,
                                            next: row.next?.id == slot.id, size: 40)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
