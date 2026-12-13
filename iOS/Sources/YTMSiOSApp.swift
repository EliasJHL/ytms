import AVFoundation
import SwiftUI
import YTMKit

@main
struct YTMSiOSApp: App {
    @State private var player: Player
    @State private var account: Account
    @State private var downloads: Downloads
    @State private var router = Router()
    @State private var sleepTimer: SleepTimer
    @Environment(\.scenePhase) private var scenePhase
    @State private var hasLoaded = false

    private let database = YTMSiOSApp.openDatabase()

    private static func openDatabase() -> AppDatabase? {
        do { return try AppDatabase(at: AppDatabase.file) } catch {
            devLog("database: \(error)")
            return nil
        }
    }

    /// As the Mac app's: a downloaded song plays from its file, offline; Opus where OpusServer starts.
    nonisolated private static func stream(_ videoID: String, downloads: Downloads) async throws -> ResolvedStream {
        if let local = await downloads.localStream(videoID) { return local }
        let stream = try await ytm.stream(videoID: videoID, opus: true)
        if stream.opusInitSegment != nil, await !OpusServer.shared.start() {
            return try await ytm.stream(videoID: videoID)
        }
        return stream
    }

    nonisolated private static func report(_ tracking: PlaybackTracking, played: TimeInterval) async {
        guard UserDefaults.standard.object(forKey: "reportHistory") as? Bool ?? true else { return }
        do {
            try await ytm.reportPlayback(tracking, played: played)
        } catch {
            await devLog("history report failed: \(error.localizedDescription)")
        }
    }

    nonisolated private static func radio(_ from: Player.RadioFrom) async throws -> Player.RadioSongs {
        let page = switch from {
        case .song(let videoID): try await ytm.radio(videoID: videoID)
        case .more(let continuation): try await ytm.radio(continuation: continuation)
        }
        return Player.RadioSongs(items: page.tracks.map(QueueItem.init), more: page.continuation)
    }

    init() {
        URLCache.shared = URLCache(memoryCapacity: 64 << 20, diskCapacity: 512 << 20)
        // Plays on with the screen locked and the silent switch on, as a music app does.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, policy: .longFormAudio)
        let downloads = Downloads()
        _downloads = State(initialValue: downloads)
        let player = Player(resolve: { try await YTMSiOSApp.stream($0, downloads: downloads) },
                            radio: YTMSiOSApp.radio, report: YTMSiOSApp.report, musicEdge: MusicEdges.find)
        let account = Account()
        if let database {
            do {
                if let saved = try database.savedQueue() { player.restore(saved) }
            } catch {
                devLog("database: couldn't read the saved queue: \(error)")
            }
            player.recent.load(from: database)
            account.searches.load(from: database)
        }
        AudioSessionEvents.watch(player)
        DesktopWidgets.start(player: player, account: account)   // the Home Screen widgets, as the Mac's desktop ones
        _player = State(initialValue: player)
        _sleepTimer = State(initialValue: SleepTimer(player: player))
        _account = State(initialValue: account)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(player)
                .environment(account)
                .environment(downloads)
                .environment(router)
                .environment(sleepTimer)
                .tint(.pink)
                .onChange(of: account.recentlyPlayedScope, initial: true) { _, scope in
                    guard let scope else { return }
                    player.recent.scope(to: scope)
                    account.searches.scope(to: scope)
                    account.saver.scope(to: scope)
                }
                .task { await load() }
        }
        // There's no quit on iOS: save the queue each time the app leaves the screen.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background else { return }
            do { try database?.saveQueue(player.saved) } catch { devLog("database: couldn't save the queue: \(error)") }
        }
    }

    private func load() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await downloads.load()
        await account.restore()
        await downloads.refreshPlaylists()
        #if DEBUG
        await playFromLaunchArgument()
        #endif
    }

    #if DEBUG
    /// `-ytmsPlay <search>` plays the first song found: the simulator has no hands to tap with.
    private func playFromLaunchArgument() async {
        guard let query = UserDefaults.standard.string(forKey: "ytmsPlay"),
              let found = try? await ytm.search(query, filter: UserDefaults.standard.bool(forKey: "ytmsVideo") ? .videos : .songs),
              let track = found.sections.flatMap(\.items).compactMap(\.track).first else { return }
        devLog("launch argument: playing a song")
        player.play([QueueItem(track)], from: query)
    }
    #endif
}

