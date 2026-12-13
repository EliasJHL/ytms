import SwiftUI
import WidgetKit
#if canImport(WidgetShared)
import WidgetShared   // the iPhone app compiles WidgetShared's files in with its own
#endif

@main
struct YTMSWidgets: WidgetBundle {
    var body: some Widget { NowPlayingWidget() }
}

/// What's playing in ytms, with its controls, in three sizes. Every button is one of WidgetShared's
/// intents, which ytms runs.
struct NowPlayingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NowPlaying", provider: Provider()) { entry in
            NowPlayingView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Now Playing")
        .description("The song playing in ytms, with its controls.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct Entry: TimelineEntry {
    var date = Date.now
    var snapshot: WidgetSnapshot
}

/// The snapshot ytms wrote last, then the Up Next songs at the times they'll start, so song changes
/// show without a reload. ytms reloads the widgets whenever it writes another snapshot (macOS lets that
/// through at most every 5 s); between those the bar and times run on their own.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(snapshot: WidgetSnapshot()) }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (Entry) -> Void) {
        completion(Entry(snapshot: WidgetSnapshot.read() ?? WidgetSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<Entry>) -> Void) {
        let snapshot = WidgetSnapshot.read() ?? WidgetSnapshot()
        let entries = snapshot.upcoming().map { Entry(date: $0.date, snapshot: $0) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
