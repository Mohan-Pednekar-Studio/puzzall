import PuzzallKit
import SwiftUI
import WidgetKit

/// Today's level, its five puzzles and the streak, on the Home and Lock Screen.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PuzzallToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .widgetURL(WidgetStyle.today)
        }
        .configurationDisplayName("Today")
        .description("Today's daily challenges and your streak.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    /// Nil until the app has been opened once.
    let today: WidgetSnapshot.Today?
}

struct TodayProvider: TimelineProvider {
    private static var sample: WidgetSnapshot {
        let day = DayKey(date: Date())
        let set = DailyChallenge.kinds(on: day, player: 1)
        return WidgetSnapshot(day: day, playerSeed: 1, level: DailyChallenge.tiers[0], solved: Set(set.prefix(2)),
                              streak: 7, freezes: 1, dayDone: false)
    }

    private func entry(_ snapshot: WidgetSnapshot?, at date: Date) -> TodayEntry {
        TodayEntry(date: date, today: snapshot?.today(on: DayKey(date: date)))
    }

    func placeholder(in context: Context) -> TodayEntry { entry(Self.sample, at: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(entry(WidgetShare.read() ?? (context.isPreview ? Self.sample : nil), at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = WidgetShare.read()
        let now = Date()
        // Now, then each of the next two midnights, when a new day's puzzles arrive.
        let midnights = (1...2).map { DayKey(date: now).offset(by: $0).date() }
        completion(Timeline(entries: ([now] + midnights).map { entry(snapshot, at: $0) }, policy: .atEnd))
    }
}

private struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .accessoryInline: inline.containerBackground(for: .widget) {}
        case .accessoryCircular: circular.containerBackground(for: .widget) {}
        case .accessoryRectangular: rectangular.containerBackground(for: .widget) {}
        default: home.containerBackground(for: .widget) { WidgetStyle.night }
        }
    }

    private var inline: some View {
        Group {
            if let today = entry.today {
                Label(today.puzzles.isEmpty ? "Puzzles pending · \(today.streak)-day streak"
                      : "\(today.solved.count) of \(today.puzzles.count) · \(today.streak)-day streak",systemImage:"flame.fill")
            } else {
                Text("Puzzall")
            }
        }
    }

    private var circular: some View {
        Gauge(value: Double(entry.today?.solved.count ?? 0), in: 0...Double(DailyChallenge.setSize)) {
            Image(systemName: "flame.fill")
        } currentValueLabel: {
            Text("\(entry.today?.streak ?? 0)")
        }
        .gaugeStyle(.accessoryCircular)
        .accessibilityLabel(summary)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let today = entry.today {
                Label("\(today.streak)-day streak", systemImage: "flame.fill").font(.headline).widgetAccentable()
                if today.puzzles.isEmpty {
                    Text("Puzzles pending")
                    Text("Open Puzzall").foregroundStyle(.secondary)
                } else {
                    Text("\(today.level.displayName) · \(today.solved.count) of \(today.puzzles.count)")
                    Text(today.next.map { "Next: \($0.displayName)" } ?? "Level cleared").foregroundStyle(.secondary)
                }
            } else {
                Text("Open Puzzall to begin")
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var home: some View {
        if let today = entry.today {
            HStack(spacing: 14) {
                overview(today)
                if family == .systemMedium { puzzles(today) }
            }
            .foregroundStyle(.white)
        } else {
            VStack(spacing: 8) {
                LevelBody(level: DailyChallenge.tiers[0], size: 56)
                Text("Open Puzzall to begin").font(.caption).multilineTextAlignment(.center)
            }
            .foregroundStyle(.white)
        }
    }

    private func overview(_ today: WidgetSnapshot.Today) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                LevelBody(level: today.level, size: 44)
                Spacer(minLength: 4)
                Label("\(today.streak)", systemImage: "flame.fill")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(today.dayDone ? .orange : .white.opacity(0.7))
                    .widgetAccentable()
                    .accessibilityLabel("\(today.streak)-day streak")
            }
            Spacer(minLength: 0)
            Text(today.level.displayName).font(.headline)
            if today.puzzles.isEmpty {
                Text("Open to prepare").font(.caption).foregroundStyle(.secondary)
            } else {
                ViewThatFits(in: .horizontal) {
                    progressStrip(today, size: 20, spacing: 4)
                    progressStrip(today, size: 16, spacing: 3)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressStrip(_ today: WidgetSnapshot.Today, size: CGFloat, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(today.puzzles) { kind in
                PuzzleProgressGlyph(family: kind,
                                    mark: today.solved.contains(kind) ? .solved : .ready,
                                    next: today.next == kind, size: size,
                                    tinted: renderingMode != .fullColor)
                    .widgetAccentable(today.solved.contains(kind) || today.next == kind)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(summary)
    }

    private func puzzles(_ today: WidgetSnapshot.Today) -> some View {
        VStack(alignment:.leading,spacing:4) {
            if today.puzzles.isEmpty { Text("Open Puzzall to prepare your daily puzzles.").font(.caption) }
            ForEach(today.puzzles) { kind in
                let done = today.solved.contains(kind)
                HStack(spacing: 5) {
                    PuzzleProgressGlyph(family: kind, mark: done ? .solved : .ready,
                                        next: kind == today.next, size: 17,
                                        tinted: renderingMode != .fullColor)
                        .widgetAccentable(done || kind == today.next)
                    Text(kind.displayName).font(.caption)
                        .foregroundStyle(done ? WidgetStyle.violet : .white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(kind.displayName + (done ? ", Solved" : kind == today.next ? ", Next puzzle" : ", Unfinished"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summary: String {
        guard let today = entry.today else { return "Puzzall" }
        if today.puzzles.isEmpty { return "Daily puzzles pending, \(today.streak)-day streak" }
        return "\(today.solved.count) of \(today.puzzles.count) solved today, \(today.streak)-day streak"
    }
}
