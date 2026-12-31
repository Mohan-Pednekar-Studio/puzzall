import PuzzleCore
import SwiftUI
import WidgetKit

@main
struct PuzzallWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        WatchTodayWidget()
        WatchPhotonWidget()
        WatchLeagueWidget()
    }
}

/// One moment of the snapshot the iPhone last sent; nil until one has arrived.
struct GlanceEntry: TimelineEntry {
    let date: Date
    let snapshot: GlanceSnapshot?
    var relevance: TimelineEntryRelevance?

    var today: WidgetSnapshot.Today? { snapshot?.today.today(on: DayKey(date: date)) }
    var bank: TokenBank? { snapshot?.photons.settled(at: date) }
    var standing: GlanceSnapshot.Standing? { snapshot?.standing(at: date) }
}

/// What the widget gallery shows before any numbers arrive.
private var sample: GlanceSnapshot {
    let now = Date()
    let day = DayKey(date: now)
    let set = DailyChallenge.kinds(on: day, player: 1)
    let today = WidgetSnapshot(day: day, playerSeed: 1, level: DailyChallenge.tiers[0], solved: Set(set.prefix(2)),
                               streak: 7, freezes: 1, dayDone: false)
    let standing = GlanceSnapshot.Standing(league: .asteroid, place: 12, size: LeagueRules.groupSize, promotes: 20,
                                           dropsFrom: 81, ends: now.addingTimeInterval(2 * 86_400), practice: true)
    return GlanceSnapshot(today: today, photons: TokenBank(stored: 7, since: now), standing: standing)
}

/// Each widget says which moments change what it shows.
struct GlanceProvider: TimelineProvider {
    let moments: @Sendable (GlanceSnapshot?, Date) -> [Date]
    var relevance: @Sendable (GlanceEntry) -> TimelineEntryRelevance? = { _ in nil }

    private func entry(_ snapshot: GlanceSnapshot?, at date: Date) -> GlanceEntry {
        var entry = GlanceEntry(date: date, snapshot: snapshot)
        entry.relevance = relevance(entry)
        return entry
    }

    func placeholder(in context: Context) -> GlanceEntry { entry(sample, at: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        completion(entry(GlanceShare.read() ?? (context.isPreview ? sample : nil), at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let snapshot = GlanceShare.read()
        let now = Date()
        let dates = moments(snapshot, now)
        // With nothing ahead, the app reloads when new numbers arrive. Without any numbers (or
        // before first unlock), look again in an hour.
        let policy: TimelineReloadPolicy = dates.count > 1 ? .atEnd
            : snapshot != nil ? .never : .after(now.addingTimeInterval(3600))
        completion(Timeline(entries: dates.map { entry(snapshot, at: $0) }, policy: policy))
    }
}

/// Now, then each of the next two midnights, when a new day's puzzles arrive.
private func midnights(from now: Date) -> [Date] {
    [now] + (1...2).map { DayKey(date: now).offset(by: $0).date() }
}

// Complications only show what the iPhone already decided: no haptic, no purchase.

struct WatchTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PuzzallWatchToday",
                            provider: GlanceProvider(moments: { _, now in midnights(from: now) },
                                                     relevance: { entry in
            // Higher in the Smart Stack while today's streak star is still open.
            entry.today.map { TimelineEntryRelevance(score: $0.dayDone ? 1 : 10) }
        })) { entry in
            TodayComplication(entry: entry).containerBackground(for: .widget) {}
        }
        .configurationDisplayName("Today")
        .description("Your streak and today's puzzles.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

private struct TodayComplication: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlanceEntry

    private var progress: String {
        guard let today = entry.today, !today.puzzles.isEmpty else { return "Today" }
        return "\(today.solved.count) of \(today.puzzles.count)"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(entry.today.map { "\($0.streak)-day streak · \(progress)" } ?? "Puzzall", systemImage: "flame.fill")
        case .accessoryCircular:
            Gauge(value: Double(entry.today?.solved.count ?? 0), in: 0...Double(DailyChallenge.setSize)) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                Text("\(entry.today?.streak ?? 0)")
            }
            .gaugeStyle(.accessoryCircular)
            .widgetAccentable()
            .accessibilityLabel(entry.today.map { "\($0.streak)-day streak, \(progress) solved" } ?? "Puzzall")
        case .accessoryCorner:
            Image(systemName: "flame.fill")
                .font(.title2)
                .widgetAccentable()
                .widgetLabel(entry.today.map { "\($0.streak) days · \(progress)" } ?? "Puzzall")
        default:
            VStack(alignment: .leading, spacing: 1) {
                if let today = entry.today {
                    Label("\(today.streak)-day streak", systemImage: "flame.fill").font(.headline).widgetAccentable()
                    if today.puzzles.isEmpty {
                        Text("Open Puzzall on iPhone")
                    } else {
                        Text("\(today.level.displayName) · \(progress)")
                        Text(today.next.map { "Next: \($0.displayName)" } ?? "Level cleared")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Open Puzzall on iPhone")
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct WatchPhotonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PuzzallWatchPhotons", provider: GlanceProvider(moments: { snapshot, now in
            snapshot?.photons.refillMoments(from: now) ?? [now]
        })) { entry in
            PhotonComplication(entry: entry).containerBackground(for: .widget) {}
        }
        .configurationDisplayName("Photons")
        .description("Your Photons and when they're full again.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

private struct PhotonComplication: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlanceEntry

    private var count: String { entry.bank.map { "\($0.stored) of \($0.capacity)" } ?? "Photons" }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(count, systemImage: "sun.max.fill")
        case .accessoryCircular:
            Gauge(value: Double(min(entry.bank?.stored ?? 0, entry.bank?.capacity ?? 1)),
                  in: 0...Double(max(entry.bank?.capacity ?? 1, 1))) {
                Image(systemName: "sun.max.fill")
            } currentValueLabel: {
                Text("\(entry.bank?.stored ?? 0)")
            }
            .gaugeStyle(.accessoryCircular)
            .widgetAccentable()
            .accessibilityLabel("\(count) Photons")
        case .accessoryCorner:
            Image(systemName: "sun.max.fill")
                .font(.title2)
                .widgetAccentable()
                .widgetLabel(count)
        default:
            VStack(alignment: .leading, spacing: 1) {
                if let bank = entry.bank {
                    Label("\(count) Photons", systemImage: "sun.max.fill").font(.headline).widgetAccentable()
                    if let full = bank.fullRefill(at: entry.date) {
                        Text("Full at \(full, style: .time)")
                    } else {
                        Text("Full")
                    }
                } else {
                    Text("Open Puzzall on iPhone")
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct WatchLeagueWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PuzzallWatchLeague", provider: GlanceProvider(moments: { snapshot, now in
            // Again when the week ends, so last week's place doesn't stay up.
            [now] + [snapshot?.standing?.ends].compactMap { $0 }.filter { $0 > now }
        })) { entry in
            LeagueComplication(entry: entry).containerBackground(for: .widget) {}
        }
        .configurationDisplayName("League")
        .description("Your place this week, the drop line and the time left.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct LeagueComplication: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlanceEntry

    /// Simulated opponents are always labelled.
    private func title(_ standing: GlanceSnapshot.Standing) -> String {
        let place = standing.place.map { " · \($0) of \(standing.size)" } ?? ""
        return "\(standing.league.displayName)\(place)"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(entry.standing.map { ($0.practice ? "Practice " : "") + title($0) } ?? "League",
                  systemImage: "trophy.fill")
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: "trophy.fill").font(.caption2).widgetAccentable()
                Text(entry.standing?.place.map(String.init) ?? "–").font(.headline)
                if entry.standing?.practice == true {
                    Text("Practice").font(.system(size: 9)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.standing.map { ($0.practice ? "Practice league, " : "") + title($0) } ?? "League")
        default:
            VStack(alignment: .leading, spacing: 1) {
                if let standing = entry.standing {
                    Label(title(standing), systemImage: "trophy.fill").font(.headline).widgetAccentable()
                    Text("\(standing.practice ? "Practice · " : "")\(standing.line)")
                    Text("Ends in \(standing.ends, style: .relative)").foregroundStyle(.secondary)
                } else {
                    Label("League", systemImage: "trophy.fill").font(.headline).widgetAccentable()
                    Text(entry.snapshot == nil ? "Open Puzzall on iPhone" : "No league place yet")
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
