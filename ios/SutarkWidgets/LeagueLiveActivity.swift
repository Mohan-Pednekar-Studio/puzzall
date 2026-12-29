import ActivityKit
import PuzzleCore
import SwiftUI
import WidgetKit

/// The system runs the elapsed clock even while the app is suspended. The
/// time is explicitly wall time, not a score or a rank; undo time is separate.
struct LeagueLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LeagueActivityAttributes.self) { context in
            HStack(spacing: 12) {
                LeagueBody(league: context.attributes.league, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(context.attributes.league.displayName) League").font(.headline)
                    Text(status(context)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 3) {
                    timer(context, width: 112).font(.title3.monospacedDigit().weight(.semibold))
                    Text(penalty(context.state)).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .foregroundStyle(.white)
            .activityBackgroundTint(Color(red: 0.07, green: 0.05, blue: 0.18))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(context.attributes.resumeURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    LeagueBody(league: context.attributes.league, size: 34)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timer(context, width: 100).font(.headline.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.league.displayName).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(status(context)) · \(penalty(context.state))")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                }
            } compactLeading: {
                LeagueBody(league: context.attributes.league, size: 24)
                    .accessibilityLabel("\(context.attributes.league.displayName) League")
            } compactTrailing: {
                timer(context, width: 62).font(.caption2.monospacedDigit().weight(.semibold))
            } minimal: {
                // The 36-point minimal presentation cannot fit both emblem and hours.
                // Keep the time visible rather than substituting an ambiguous decoration.
                timer(context, width: 34).font(.system(size: 9, weight: .semibold, design: .monospaced))
            }
            .widgetURL(context.attributes.resumeURL)
        }
    }

    @ViewBuilder
    private func timer(_ context: ActivityViewContext<LeagueActivityAttributes>, width: CGFloat) -> some View {
        if context.isStale || context.state.expiresAt <= context.state.openedAt {
            Text("—").accessibilityLabel("League timer expired")
        } else {
            Text(timerInterval: context.state.openedAt...context.state.expiresAt, countsDown: false, showsHours: true)
                .multilineTextAlignment(.trailing)
                .lineLimit(1).minimumScaleFactor(0.6).frame(width: width, alignment: .trailing)
                .accessibilityLabel("League elapsed wall time")
                .accessibilityValue(Text(timerInterval: context.state.openedAt...context.state.expiresAt, countsDown: false, showsHours: true))
        }
    }

    private func status(_ context: ActivityViewContext<LeagueActivityAttributes>) -> String {
        if context.isStale { return "Attempt expired" }
        return context.state.practice ? "Practice · elapsed" : "League · elapsed"
    }

    private func penalty(_ state: LeagueActivityAttributes.ContentState) -> String {
        let seconds = state.penaltySeconds.isFinite ? Int(min(max(0, state.penaltySeconds), Double(Int32.max))) : 0
        return seconds == 0 ? "Wall time" : "+\(seconds)s undo · score time"
    }
}
