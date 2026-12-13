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
        .tabViewBottomAccessory {
            MiniPlayer()
        }
        .fullScreenCover(isPresented: $router.showsNowPlaying) {
            NowPlayingScreen()
        }
        .sheet(item: Binding { router.savingToPlaylist.map(Songs.init) } set: { router.savingToPlaylist = $0?.items }) {
            SaveToPlaylistSheet(songs: $0.items)
        }
        .sheet(isPresented: $signingIn) { SignInSheet() }
        .alert("Something went wrong", isPresented: $account.showsProblem, presenting: account.problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
        .alert("Couldn't Download", isPresented: $downloads.showsProblem, presenting: downloads.problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
        .onChange(of: account.hasRestored) { _, restored in
            guard restored, !offeredSignIn, account.accounts.isEmpty else { return }
            offeredSignIn = true
            signingIn = true
        }
    }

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
