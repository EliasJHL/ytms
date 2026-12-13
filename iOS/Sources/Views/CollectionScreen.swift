import SwiftUI
import YTMKit

/// An album or playlist: its cover and title, Play and Shuffle, its menu, then its songs; all of them load,
/// page after page, as on the Mac.
struct CollectionScreen: View {
    let browseID: String
    @State private var page: CollectionPage?
    @State private var tracks: [Track] = []
    @State private var error: String?
    @State private var confirmingDelete = false
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let page {
                CollectionHeader(art: page.thumbnails.url(atLeast: 544), title: page.title, kicker: kicker(page),
                                 by: page.artists, summary: page.summary ?? page.description, isEmpty: tracks.isEmpty,
                                 play: playAll, shuffle: shuffleAll) {
                    menu(page)
                }
                .listRowSeparator(.hidden)
                ForEach(Array(tracks.enumerated()), id: \.offset) { n, track in
                    TrackRow(track: track, number: n + 1, showsArtwork: !page.isAlbum) {
                        Playing.play(tracks, from: track, on: player, source: page.title, origin: origin(page))
                    }
                    .swipeActions(edge: .trailing) {
                        if page.isEditable {
                            Button("Remove", systemImage: "minus.circle", role: .destructive) { remove(track) }
                        }
                    }
                    .swipeActions(edge: .leading) {
                        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                            player.playNext([QueueItem(track)])
                        }
                        .tint(.indigo)
                    }
                }
            }
        }
        .listStyle(.plain)
        .pageStatus {
            if let error, page == nil {
                LoadFailure(title: "Couldn't load this page", error: error, retry: load)
            } else if page == nil {
                ProgressView()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete “\(page?.title ?? "")”?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Playlist", role: .destructive) {
                Task { if await account.deletePlaylist(browseID) { dismiss() } }
            }
        } message: {
            Text("It's deleted from your YouTube Music account, on every device.")
        }
        .refreshable { await load() }
        .task(id: "\(browseID) \(account.saver.revision(of: browseID))") { await load() }
    }

    @ViewBuilder private func menu(_ page: CollectionPage) -> some View {
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
            player.playNext(tracks.map(QueueItem.init))
        }
        Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
            player.addToQueue(tracks.map(QueueItem.init))
        }
        if account.isSignedIn {
            Button("Save to Playlist…", systemImage: "text.badge.plus") {
                router.savingToPlaylist = tracks.map(QueueItem.init)
            }
        }
        let item = downloadItem(page)
        let downloaded = downloads.contains(item: item.id)
        Button(downloaded ? "Remove Download" : "Download", systemImage: downloaded ? "trash" : "arrow.down.circle") {
            if downloaded { downloads.remove(item) } else { downloads.download(item, tracks: tracks) }
        }
        if let url = URL(string: "https://music.youtube.com/playlist?list=\(browseID.trimmingPrefix("VL"))"),
           !page.isAlbum {
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
        }
        if page.isEditable {
            Button("Delete Playlist…", systemImage: "trash", role: .destructive) { confirmingDelete = true }
        }
    }

    private func kicker(_ page: CollectionPage) -> String {
        if page.isEditable { return String(localized: "Playlist · by you") }
        return page.subtitle.replacingOccurrences(of: " • ", with: " · ")
    }

    /// What Recently played keeps for a play from here: the album or playlist, as the Mac's CollectionView.
    private func origin(_ page: CollectionPage) -> ShelfItem {
        let subtitle = page.artists.map(\.name).joined(separator: ", ")
        guard page.isAlbum else {
            return .playlist(PlaylistCard(browseID: browseID, title: page.title, subtitle: subtitle,
                                          thumbnails: page.thumbnails))
        }
        return .album(AlbumCard(browseID: browseID, title: page.title, subtitle: subtitle, artists: page.artists,
                                thumbnails: page.thumbnails, isExplicit: false))
    }

    private func downloadItem(_ page: CollectionPage) -> DownloadItem {
        DownloadItem(id: browseID, kind: page.isAlbum ? .album : .playlist, title: page.title,
                     subtitle: page.artists.map(\.name).joined(separator: ", "),
                     artworkURL: page.thumbnails.url(atLeast: 400), videoIDs: [])
    }

    private func playAll() {
        guard let page, let first = tracks.first else { return }
        player.play(tracks.map(QueueItem.init), from: page.title, recording: origin(page).played(starting: first))
    }

    private func shuffleAll() {
        guard let page else { return }
        Playing.shuffle(tracks, on: player, source: page.title, origin: origin(page))
    }

    private func remove(_ track: Track) {
        tracks.removeAll { $0 == track }
        Task {
            do {
                try await ytm.removePlaylistEntries(browseID, [track])
            } catch {
                account.fail("Couldn't remove the song", error)
                await load()
            }
        }
    }

    private func load() async {
        do {
            let first = try await ytm.collection(browseID)
            page = first
            error = nil
            var all = first.tracks, token = first.continuation
            tracks = all
            // ponytail: up to 50 more pages (~5,000 songs), as the Mac's.
            for _ in 0..<50 {
                guard let next = token else { break }
                let more = try await ytm.collection(continuation: next)
                all += more.tracks
                token = more.continuation
                tracks = all
            }
        } catch is CancellationError {
        } catch where page == nil {
            self.error = error.localizedDescription
        } catch {}   // the first songs show; the rest stay unloaded
    }
}

/// An album's, playlist's or Liked Songs' head: its cover big, title, who by, and Play, Shuffle and More.
struct CollectionHeader<MenuItems: View>: View {
    let art: URL?
    let title: String
    let kicker: String
    var by: [BrowseLink] = []
    var summary: String?
    var isEmpty = false
    let play: () -> Void
    let shuffle: () -> Void
    @ViewBuilder let menuItems: MenuItems
    @State private var showsSummary = false
    @Environment(Router.self) private var router

    var body: some View {
        VStack(spacing: 10) {
            ArtworkView(url: art)
                .frame(width: 240, height: 240)
                .clipShape(.rect(cornerRadius: 12))
                .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
            Text(title).font(.title2.bold()).multilineTextAlignment(.center)
            if let artist = by.first(where: { $0.browseID != nil }), let id = artist.browseID {
                // A button, not a NavigationLink: in a List row a link takes the whole row, Play and Shuffle with it.
                Button(by.map(\.name).joined(separator: ", ")) { router.open(.artist(id)) }
                    .font(.headline)
                    .buttonStyle(.borderless)
            }
            if !kicker.isEmpty {
                Text(kicker).font(.subheadline).foregroundStyle(.secondary)
            }
            if let summary, !summary.isEmpty {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(showsSummary ? nil : 2)
                    .onTapGesture { showsSummary.toggle() }
            }
            HStack(spacing: 12) {
                Button(action: play) {
                    Label("Play", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Button(action: shuffle) {
                    Label("Shuffle", systemImage: "shuffle").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Menu { menuItems } label: {
                    Image(systemName: "ellipsis").frame(width: 22, height: 22)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .accessibilityLabel("More")
            }
            .controlSize(.large)
            .fontWeight(.semibold)
            .disabled(isEmpty)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// Liked Songs: the account's, newest first.
struct LikedSongsScreen: View {
    @State private var error: String?
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Router.self) private var router

    private static let download = DownloadItem(id: "VLLM", kind: .playlist, title: "Liked Songs", subtitle: "",
                                               artworkURL: nil, videoIDs: [])

    var body: some View {
        let tracks = account.liked ?? []
        List {
            if account.liked != nil {
                CollectionHeader(art: tracks.first?.thumbnails.url(atLeast: 544), title: "Liked Songs",
                                 kicker: tracks.count == 1 ? "1 song" : "\(tracks.count) songs", isEmpty: tracks.isEmpty,
                                 play: { play(tracks, at: 0) }, shuffle: {
                                     Playing.shuffle(tracks, on: player, source: "Liked Songs")
                                 }) {
                    Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
                        player.addToQueue(tracks.map(QueueItem.init))
                    }
                    let downloaded = downloads.contains(item: Self.download.id)
                    Button(downloaded ? "Remove Download" : "Download",
                           systemImage: downloaded ? "trash" : "arrow.down.circle") {
                        if downloaded {
                            downloads.remove(Self.download)
                        } else {
                            downloads.download(Self.download, tracks: tracks)
                        }
                    }
                }
                .listRowSeparator(.hidden)
            }
            ForEach(tracks) { track in
                TrackRow(track: track) { play(tracks, at: tracks.firstIndex(of: track) ?? 0) }
                    .swipeActions {
                        Button("Unlike", systemImage: "heart.slash", role: .destructive) {
                            Task { await account.setLiked(false, videoID: track.videoID) }
                        }
                    }
            }
        }
        .listStyle(.plain)
        .pageStatus {
            if !account.isSignedIn {
                ContentUnavailableView("Sign in to see your likes", systemImage: "heart",
                                       description: Text("Settings › Sign In"))
            } else if let error, account.liked == nil {
                LoadFailure(title: "Couldn't load Liked Songs", error: error, retry: load)
            } else if account.liked == nil {
                ProgressView()
            } else if tracks.isEmpty {
                ContentUnavailableView("No liked songs yet", systemImage: "heart")
            }
        }
        .navigationTitle("Liked Songs")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task(id: account.identity) { await load() }
    }

    private func play(_ tracks: [Track], at index: Int) {
        guard tracks.indices.contains(index) else { return }
        Playing.play(tracks, from: tracks[index], on: player, source: "Liked Songs",
                     origin: .playlist(PlaylistCard(browseID: "VLLM", title: "Liked Songs", subtitle: "Playlist",
                                                    thumbnails: tracks[index].thumbnails)))
    }

    private func load() async {
        guard account.isSignedIn else { return }
        do { try await account.loadLiked() } catch { self.error = error.localizedDescription }
    }
}
