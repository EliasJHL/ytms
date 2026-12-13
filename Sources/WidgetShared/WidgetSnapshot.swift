import Foundation

/// What the desktop widgets show. ytms writes it whenever the song, play state, like or Up Next
/// changes, and the widget extension reads it; the songs' covers sit beside it as small JPEGs.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct Song: Codable, Equatable, Sendable {
        /// The queue entry's id, so Up Next can play this one.
        public var id: String
        public var title: String
        public var artist: String
        /// Its cover's file in `folder`. The widget draws a blank square while it isn't there.
        public var cover: String?
        public var duration: Double?
        /// For an Up Next song, whether it's liked, for when it's the one playing; nil while signed out.
        public var isLiked: Bool?

        public init(id: String, title: String, artist: String, cover: String? = nil, duration: Double? = nil,
                    isLiked: Bool? = nil) {
            (self.id, self.title, self.artist, self.cover, self.duration) = (id, title, artist, cover, duration)
            self.isLiked = isLiked
        }
    }

    /// Nil: nothing playing.
    public var song: Song?
    public var isPlaying: Bool
    /// Seconds into the song at `date`; while it plays, the widget's bar and times run on from there.
    public var position: Double
    public var duration: Double
    /// A live stream: no length; the bar sits full over LIVE. Nil, as older snapshots have it, means no.
    public var isLive: Bool?
    public var date: Date
    /// Nil while signed out: there's no Like button then.
    public var isLiked: Bool?
    /// The next few songs, at most four.
    public var upNext: [Song]

    public init(song: Song? = nil, isPlaying: Bool = false, position: Double = 0, duration: Double = 0,
                isLive: Bool? = nil, date: Date = .now, isLiked: Bool? = nil, upNext: [Song] = []) {
        (self.song, self.isPlaying, self.position, self.duration) = (song, isPlaying, position, duration)
        self.isLive = isLive
        (self.date, self.isLiked, self.upNext) = (date, isLiked, upNext)
    }

    /// This, then each Up Next song from when the one before it ends, as the queue plays on: the widget's
    /// timeline, so a song change shows on time without ytms asking for a reload, which macOS throttles.
    /// Crossfades hand over a little sooner; ytms's next snapshot puts that right.
    public func upcoming() -> [WidgetSnapshot] {
        var entries = [self], current = self
        guard isPlaying else { return entries }
        while let next = current.upNext.first, current.duration > 0 {
            let starts = current.start.addingTimeInterval(current.duration)
            current = WidgetSnapshot(song: next, isPlaying: true, position: 0, duration: next.duration ?? 0,
                                     date: starts, isLiked: next.isLiked, upNext: Array(current.upNext.dropFirst()))
            entries.append(current)
        }
        return entries
    }

    /// When the song started, had it played straight through: the widget's timers count from it.
    public var start: Date { date.addingTimeInterval(-position) }

    /// Seconds into the song at `now`; still while paused.
    public func position(at now: Date) -> Double {
        isPlaying ? position + now.timeIntervalSince(date) : position
    }

    /// Whether the widgets should show this instead of `old`: something besides the clock changed,
    /// or the clock jumped (a seek) by more than 2 s. Playback's own ticks don't count.
    public func needsReload(from old: WidgetSnapshot?) -> Bool {
        guard let old else { return true }
        var new = self, was = old
        (new.position, new.date, was.position, was.date) = (0, .distantPast, 0, .distantPast)
        return new != was || abs(position(at: date) - old.position(at: date)) > 2
    }
}

// MARK: - On disk

extension WidgetSnapshot {
    /// `~/Library/Application Support/ytms/Widgets`, in ytms's own folder: the widget extension's
    /// entitlements let its sandbox read just this one (Packaging/Widgets.entitlements). The real home,
    /// not the sandbox's container, which is what `NSHomeDirectory()` gives the extension. A debug build,
    /// ytms-dev, has `Widgets Dev`, so its widgets never show what an installed ytms plays (package.sh).
    public static let folder: URL = {
        #if os(iOS)
        // On iPhone, the app and its widgets share an App Group's container instead.
        let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.com.eliasjhl.ytms") ?? FileManager.default.temporaryDirectory
        return group.appending(path: "Widgets", directoryHint: .isDirectory)
        #else
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        let isDev = Bundle.main.bundleIdentifier?.hasPrefix("com.kasvith.ytms.dev") == true
        let name = isDev ? "Widgets Dev" : "Widgets"
        return URL(filePath: home, directoryHint: .isDirectory)
            .appending(path: "Library/Application Support/ytms/\(name)", directoryHint: .isDirectory)
        #endif
    }()

    public static let fileName = "snapshot.json"

    /// What ytms last wrote; nil before it ever has.
    public static func read() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: folder.appending(path: fileName)) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    public func write() throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Self.folder.appending(path: Self.fileName), options: .atomic)
    }
}
