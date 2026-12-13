import SwiftUI
import YTMKit

/// A page a link pushes on the tab's stack: the Mac's sidebar pages, as the iPhone opens them.
enum Page: Hashable {
    /// An album (`MPREb_…`) or a playlist (`VL…`).
    case collection(String)
    /// An artist (`UC…`).
    case artist(String)
    /// A page Explore's buttons open: New releases, Charts, Moods & genres, one mood or genre.
    case browse(String, params: String?, title: String?)
    case liked, downloads, history
    case library(LibrarySection)
    case settings
}

extension ShelfItem {
    /// The page a card opens; nil for songs, which play.
    var destination: Page? {
        switch self {
        case .album(let a): .collection(a.browseID)
        case .playlist(let p): p.browseID == "VLLM" ? .liked : .collection(p.browseID)
        case .artist(let a): .artist(a.browseID)
        case .button(let b): .browse(b.browseID, params: b.params, title: b.title)
        case .track: nil
        }
    }
}

extension View {
    /// Where each tab's stack takes a `Page`.
    func pageDestinations() -> some View {
        navigationDestination(for: Page.self) { page in
            switch page {
            case .collection(let id): CollectionScreen(browseID: id)
            case .artist(let id): ArtistScreen(browseID: id)
            case .browse(let id, let params, let title): BrowseScreen(browseID: id, params: params, title: title)
            case .liked: LikedSongsScreen()
            case .downloads: DownloadsScreen()
            case .history: HistoryScreen()
            case .library(let section): LibrarySectionScreen(section: section)
            case .settings: SettingsScreen()
            }
        }
    }
}

/// The tab whose stack a link from Now Playing goes onto, and that stack: Now Playing closes, then it opens.
@MainActor @Observable
final class Router {
    enum Tab: Hashable { case home, explore, library, search }
    var tab = Tab.home
    var paths: [Tab: NavigationPath] = [:]
    var showsNowPlaying = false
    /// The songs Add to Playlist's sheet is open for.
    var savingToPlaylist: [QueueItem]?
    /// A link opened from outside (`ytms://open?url=…`), for Search to look up.
    var link: String?

    /// `ytms://open?url=…`: Search shows what the link plays or opens.
    func handle(_ url: URL) {
        guard url.scheme == "ytms",
              let link = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first(where: { $0.name == "url" })?.value else { return }
        showsNowPlaying = false
        tab = .search
        self.link = link
    }

    func path(_ tab: Tab) -> Binding<NavigationPath> {
        Binding { self.paths[tab] ?? NavigationPath() } set: { self.paths[tab] = $0 }
    }

    /// Opens `page` on the tab showing, from anywhere (Now Playing, a song's menu).
    func open(_ page: Page) {
        showsNowPlaying = false
        paths[tab, default: NavigationPath()].append(page)
    }
}

extension View {
    /// A page's loading, empty or error state, centred over it.
    func pageStatus(@ViewBuilder _ status: () -> some View) -> some View {
        overlay { status() }
    }
}
