import SwiftUI
import YTMKit

/// An album or playlist: its cover and title, Play and Shuffle, its menu, then its songs; all of them load,
/// page after page, as on the Mac. The account's own playlist is shaped through the Mac's PlaylistSongs: Edit
/// moves songs, a swipe takes one out, and its details, order and new songs are in its menu.
struct CollectionScreen: View {
    let browseID: String
    @State private var page: CollectionPage?
    @State private var songs = PlaylistSongs()
    @State private var error: String?
    @State private var confirmingDelete = false
    @State private var editingDetails = false
    @State private var addingSongs = false
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        let tracks = songs.tracks
        List {
            if let page {
                CollectionHeader(art: page.thumbnails.url(atLeast: 544), title: songs.title, kicker: kicker(page),
                                 by: page.artists, summary: page.summary ?? songs.about, isEmpty: tracks.isEmpty,
                                 play: playAll, shuffle: shuffleAll) {
                    menu(page)
                }
                .listRowSeparator(.hidden)
                .moveDisabled(true)
                .deleteDisabled(true)
                ForEach(Array(tracks.enumerated()), id: \.offset) { n, track in
                    TrackRow(track: track, number: n + 1, showsArtwork: !page.isAlbum) {
                        Playing.play(tracks, from: track, on: player, source: page.title, origin: origin(page))
                    }
                    .swipeActions(edge: .leading) {
                        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                            player.playNext([QueueItem(track)])
                        }
                        .tint(.indigo)
                    }
                }
                .onMove(perform: moveAction)
                .onDelete(perform: deleteAction)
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
        .toolbar {
            if songs.canMove { EditButton() }
        }
        .confirmationDialog("Delete “\(songs.title)”?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Playlist", role: .destructive) {
                Task { if await account.deletePlaylist(browseID) { dismiss() } }
            }
        } message: {
            Text("It's deleted from your YouTube Music account, on every device.")
        }
        .sheet(isPresented: $editingDetails) { PlaylistDetailsSheet(songs: songs) }
        .sheet(isPresented: $addingSongs) { PlaylistAddSongsSheet(songs: songs, suggestions: page?.suggestions) }
        .onAppear { account.saver.undoManager = undoManager }   // shake to undo a move or a removal
        .refreshable { await load() }
        .task(id: "\(browseID) \(account.saver.revision(of: browseID)) \(songs.reloads)") { await load() }
    }

    @ViewBuilder private func menu(_ page: CollectionPage) -> some View {
        let tracks = songs.tracks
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
        if !page.isAlbum, let url = URL(string: "https://music.youtube.com/playlist?list=\(browseID.trimmingPrefix("VL"))") {
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
        }
        if songs.canShape {
            Section {
                Button("Add Songs…", systemImage: "plus") { addingSongs = true }
                Button("Edit Details…", systemImage: "pencil") { editingDetails = true }
                if !songs.sorts.isEmpty {
                    Picker(selection: Binding { songs.sort } set: { songs.sort = $0 }) {
                        ForEach(songs.sorts, id: \.self) { Text($0.title).tag(Optional($0)) }
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                    .pickerStyle(.menu)
                }
            }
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
        guard let page, let first = songs.tracks.first else { return }
        player.play(songs.tracks.map(QueueItem.init), from: page.title, recording: origin(page).played(starting: first))
    }

    private func shuffleAll() {
        guard let page else { return }
        Playing.shuffle(songs.tracks, on: player, source: page.title, origin: origin(page))
    }

    /// Only the account's own playlist, all of it loaded, moves; in Manual order alone.
    private var moveAction: ((IndexSet, Int) -> Void)? {
        guard songs.canMove else { return nil }
        return { move(from: $0, to: $1) }
    }

    private var deleteAction: ((IndexSet) -> Void)? {
        guard songs.canShape else { return nil }
        return { remove(at: $0) }
    }

    /// Edit's drag: the rows go just before the one now under them.
    private func move(from offsets: IndexSet, to destination: Int) {
        let tracks = songs.tracks
        songs.move(offsets.map { tracks[$0] }, before: destination < tracks.count ? tracks[destination] : nil)
    }

    private func remove(at offsets: IndexSet) {
        let tracks = songs.tracks
        songs.remove(offsets.map { tracks[$0] })
    }

    private func load() async {
        do {
            let first = try await ytm.collection(browseID)
            page = first
            error = nil
            var tracks = first.tracks, token = first.continuation
            songs.show(tracks, of: first, browseID: browseID, account: account, complete: token == nil)
            // ponytail: up to 50 more pages (~5,000 songs), as the Mac's.
            for _ in 0..<50 {
                guard let next = token else { break }
                let more = try await ytm.collection(continuation: next)
                tracks += more.tracks
                token = more.continuation
                songs.show(tracks, of: first, browseID: browseID, account: account, complete: token == nil)
            }
        } catch is CancellationError {
        } catch where page == nil {
            self.error = error.localizedDescription
        } catch {}   // the first songs show; the rest stay unloaded
    }
}

/// Edit Details: the playlist's name, description and who sees it, saved through PlaylistSongs as on the Mac.
private struct PlaylistDetailsSheet: View {
    let songs: PlaylistSongs
    @State private var title = ""
    @State private var about = ""
    @State private var privacy: PlaylistPrivacy?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                TextField("Description", text: $about, axis: .vertical).lineLimit(3...8)
                if privacy != nil {
                    Picker("Visibility", selection: $privacy) {
                        Text("Private").tag(Optional(PlaylistPrivacy.private))
                        Text("Unlisted").tag(Optional(PlaylistPrivacy.unlisted))
                        Text("Public").tag(Optional(PlaylistPrivacy.public))
                    }
                }
            }
            .navigationTitle("Edit Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        songs.save(title: title.trimmingCharacters(in: .whitespaces), about: about, privacy: privacy)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                title = songs.title
                about = songs.about
                privacy = songs.privacy
            }
        }
    }
}

/// Add Songs: YouTube Music's suggestions for the playlist (or the playing song's radio), and a search for songs.
private struct PlaylistAddSongsSheet: View {
    let songs: PlaylistSongs
    let suggestions: String?
    @State private var suggested: [Track] = []
    @State private var refresh: String?
    @State private var query = ""
    @State private var results: [Track] = []
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section(query.isEmpty ? "Suggested" : "Songs") {
                    ForEach(query.isEmpty ? suggested : results) { track in
                        row(track)
                    }
                }
            }
            .listStyle(.plain)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find songs")
            .navigationTitle("Add Songs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if query.isEmpty, refresh != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Refresh", systemImage: "arrow.clockwise") { Task { await suggest(from: refresh) } }
                    }
                }
            }
            .task { await suggest(from: suggestions) }
            .task(id: query) { await search() }
        }
    }

    private func row(_ track: Track) -> some View {
        let added = songs.tracks.contains { $0.videoID == track.videoID }
        return HStack(spacing: 12) {
            ArtworkView(url: track.thumbnails.url(atLeast: 120))
                .frame(width: 44, height: 44)
                .clipShape(.rect(cornerRadius: 5))
            VStack(alignment: .leading) {
                Text(track.title).lineLimit(1)
                Text(track.artists.map(\.name).joined(separator: ", "))
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button(added ? "Added" : "Add", systemImage: added ? "checkmark.circle.fill" : "plus.circle") {
                if added {
                    songs.remove(songs.tracks.filter { $0.videoID == track.videoID })
                } else {
                    songs.add([track], before: nil)
                }
            }
            .labelStyle(.iconOnly)
            .font(.title2)
            .buttonStyle(.borderless)
        }
    }

    /// As the Mac's: YouTube Music's suggestions; a playlist it has none for gets the playing song's radio.
    private func suggest(from token: String?) async {
        if let token, let page = try? await ytm.playlistSuggestions(token), !page.tracks.isEmpty {
            suggested = page.tracks
            refresh = page.refresh
        } else if let playing = player.current, let radio = try? await ytm.radio(videoID: playing.videoID) {
            suggested = Array(radio.tracks.prefix(8))
            refresh = nil
        }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return results = [] }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled, let found = try? await ytm.search(text, filter: .songs) else { return }
        results = found.sections.flatMap(\.items).compactMap(\.track)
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
                    // An HStack, not a Label: the prominent style dropped the Label's icon.
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                        Text("Play")
                    }
                    .frame(maxWidth: .infinity)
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
