import SwiftUI
import YTMKit

/// The tabs (Home, Explore, Library, Search), the song playing over the tab bar, and Now Playing over all.
struct RootView: View {
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Router.self) private var router
    /// Sign-in opens by itself once, the first time ytms starts with no account.
    @AppStorage("offeredSignIn") private var offeredSignIn = false
    @State private var signingIn = false

    var body: some View {
        @Bindable var router = router
        @Bindable var account = account
        @Bindable var downloads = downloads
        TabView(selection: $router.tab) {
            Tab("Home", systemImage: "house.fill", value: Router.Tab.home) {
                stack(.home) { HomeScreen() }
            }
            Tab("Explore", systemImage: "safari.fill", value: Router.Tab.explore) {
                stack(.explore) { BrowseScreen(browseID: "FEmusic_explore", title: "Explore") }
            }
            Tab("Library", systemImage: "music.note.list", value: Router.Tab.library) {
                stack(.library) { LibraryScreen() }
            }
            Tab(value: Router.Tab.search, role: .search) {
                stack(.search) { SearchScreen() }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .modifier(MiniPlayerAccessory(isShown: player.current != nil))
        .fullScreenCover(isPresented: $router.showsNowPlaying) {
            NowPlayingScreen()
        }
        .sheet(item: Binding { router.savingToPlaylist.map(Songs.init) } set: { router.savingToPlaylist = $0?.items }) {
            SaveToPlaylistSheet(songs: $0.items)
        }
        .sheet(isPresented: $signingIn) { SignInSheet() }
        .onOpenURL { router.handle($0) }
        .alert("Something went wrong", isPresented: $account.showsProblem, presenting: account.problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
        .alert("Couldn't Download", isPresented: $downloads.showsProblem, presenting: downloads.problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
        #if DEBUG
        .task { await openFromLaunchArguments() }
        #endif
        .onChange(of: account.hasRestored) { _, restored in
            guard restored, !offeredSignIn, account.accounts.isEmpty else { return }
            offeredSignIn = true
            signingIn = true
        }
    }

    #if DEBUG
    /// `-ytmsTab library`, `-ytmsOpen artist:UC…|collection:VL…|liked|history|downloads|settings`,
    /// `-ytmsNowPlaying YES` (`-ytmsPanel lyrics|queue`): screens to look at in the simulator.
    private func openFromLaunchArguments() async {
        let args = UserDefaults.standard
        offeredSignIn = true
        switch args.string(forKey: "ytmsTab") {
        case "explore": router.tab = .explore
        case "library": router.tab = .library
        case "search": router.tab = .search
        default: break
        }
        if let open = args.string(forKey: "ytmsOpen") {
            let (kind, id) = (open.prefix { $0 != ":" }, String(open.drop { $0 != ":" }.dropFirst()))
            let page: Page? = switch kind {
            case "artist": .artist(id)
            case "collection": .collection(id)
            case "liked": .liked
            case "history": .history
            case "downloads": .downloads
            case "settings": .settings
            case "albums": .library(.albums)
            default: nil
            }
            if let page { router.open(page) }
        }
        if let link = args.string(forKey: "ytmsLink") {
            router.tab = .search
            router.link = link
        }
        if args.bool(forKey: "ytmsNowPlaying") {
            try? await Task.sleep(for: .seconds(6))
            router.showsNowPlaying = true
        }
    }
    #endif

    private func stack(_ tab: Router.Tab, @ViewBuilder _ root: () -> some View) -> some View {
        NavigationStack(path: router.path(tab)) {
            root().pageDestinations()
        }
    }

    /// The songs a sheet is open for, as `sheet(item:)` wants them.
    private struct Songs: Identifiable {
        let items: [QueueItem]
        var id: [UUID] { items.map(\.id) }
    }
}

/// The mini player over the tab bar; from iOS 26.1, only while there's a song.
private struct MiniPlayerAccessory: ViewModifier {
    let isShown: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: isShown) { MiniPlayer() }
        } else {
            content.tabViewBottomAccessory { MiniPlayer() }
        }
    }
}
