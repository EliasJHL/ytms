import SwiftUI
import YTMKit

/// A song as a list row: cover, title, artist, and its menu. The one playing shows it.
struct TrackRow: View {
    let track: Track
    /// A chart's or album's number in place of the cover.
    var number: Int?
    var showsArtwork = true
    let play: () -> Void
    @Environment(Player.self) private var player
    @Environment(Downloads.self) private var downloads

    var body: some View {
        let isCurrent = player.current?.videoID == track.videoID
        HStack(spacing: 12) {
            if let number, !showsArtwork {
                Text("\(number)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 26)
            } else if showsArtwork {
                ArtworkView(url: track.thumbnails.url(atLeast: 120))
                    .frame(width: 48, height: 48)
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay {
                        if isCurrent {
                            Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                                .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(.black.opacity(0.45), in: .rect(cornerRadius: 6))
                        }
                    }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    if track.isExplicit {
                        Image(systemName: "e.square.fill").font(.caption)
                    }
                    if downloads.contains(track.videoID) {
                        Image(systemName: "arrow.down.circle.fill").font(.caption)
                    }
                    Text(track.note ?? track.artists.map(\.name).joined(separator: ", "))
                        .lineLimit(1)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let duration = track.duration, !showsArtwork {
                Text(timeText(duration)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Menu {
                SongMenu(track: track)
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 32, height: 44)
                    .contentShape(.rect)
            }
            .foregroundStyle(.secondary)
        }
        .contentShape(.rect)
        .onTapGesture(perform: play)
        .contextMenu { SongMenu(track: track) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Play", play)
    }
}

/// A song's actions, as the Mac's SongMenu: play next, queue, radio, like, playlists, download, its pages.
struct SongMenu: View {
    let track: Track
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Router.self) private var router

    var body: some View {
        Section {
            Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                player.playNext([QueueItem(track)])
            }
            Button("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") {
                player.addToQueue([QueueItem(track)])
            }
            Button("Start Radio", systemImage: "dot.radiowaves.left.and.right") {
                Task { await player.playRadio(from: QueueItem(track)) }
            }
        }
        if account.isSignedIn {
            Section {
                let liked = account.likedIDs.contains(track.videoID)
                Button(liked ? "Remove from Liked Songs" : "Like", systemImage: liked ? "heart.slash" : "heart") {
                    Task { await account.setLiked(!liked, videoID: track.videoID) }
                }
                Button("Dislike", systemImage: "hand.thumbsdown") {
                    // As YouTube Music does: a disliked song that's playing is skipped at once.
                    if player.current?.videoID == track.videoID { player.next() }
                    Task { await account.rate(track.videoID, .dislike) }
                }
                Button("Save to Playlist…", systemImage: "text.badge.plus") {
                    router.savingToPlaylist = [QueueItem(track)]
                }
            }
        }
        Section {
            let downloaded = downloads.contains(track.videoID)
            Button(downloaded ? "Remove Download" : "Download",
                   systemImage: downloaded ? "trash" : "arrow.down.circle") {
                if downloaded { downloads.remove(videoID: track.videoID) } else { downloads.download(track) }
            }
            if let album = track.album?.browseID {
                Button("Go to Album", systemImage: "square.stack") { router.open(.collection(album)) }
            }
            if let artist = track.artists.lazy.compactMap(\.browseID).first {
                Button("Go to Artist", systemImage: "music.microphone") { router.open(.artist(artist)) }
            }
            if let url = URL(string: "https://music.youtube.com/watch?v=\(track.videoID)") {
                ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
            }
        }
    }
}

/// A square card (round for an artist) with its title and subtitle under it.
struct CardTile: View {
    let item: ShelfItem
    var width: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ArtworkView(url: art)
                .frame(width: width, height: item.track?.isVideo == true ? width * 9 / 16 : width)
                .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 8)))
            Text(item.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            if !item.subtitle.isEmpty {
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: width, alignment: .leading)
        .multilineTextAlignment(.leading)
    }

    private var art: URL? {
        if let track = item.track, track.isVideo {
            return URL(string: "https://i.ytimg.com/vi/\(track.videoID)/mqdefault.jpg")
        }
        let url = item.thumbnails.url(atLeast: 300)
        return item.isArtist ? url?.artwork(size: 300) : url
    }
}

/// A card that plays its song, or opens its album, playlist or artist.
struct ShelfCard: View {
    let item: ShelfItem
    /// The songs of the shelf it's on, to play from it; empty starts the song's radio, as Home does.
    var shelfTracks: [Track] = []
    var source: String?
    var width: CGFloat = 150
    @Environment(Player.self) private var player

    var body: some View {
        Group {
            if let page = item.destination {
                NavigationLink(value: page) { CardTile(item: item, width: width) }
            } else if let track = item.track {
                Button { play(track) } label: { CardTile(item: item, width: width) }
                    .contextMenu { SongMenu(track: track) }
            }
        }
        .buttonStyle(.plain)
    }

    private func play(_ track: Track) {
        if shelfTracks.count > 1 {
            Playing.play(shelfTracks, from: track, on: player, source: source)
        } else {
            Playing.playRadio(from: track, on: player)
        }
    }
}

/// The Mac's TrackActions' plays: a tap on the song playing pauses it rather than starting over.
@MainActor
enum Playing {
    static func play(_ tracks: [Track], from start: Track, on player: Player, source: String? = nil,
                     origin: ShelfItem? = nil) {
        if player.current?.videoID == start.videoID { return player.togglePlay() }
        player.play(tracks.map(QueueItem.init), startingAt: tracks.firstIndex(of: start) ?? 0, from: source,
                    recording: origin?.played(starting: start) ?? .track(start))
    }

    static func playRadio(from start: Track, on player: Player) {
        if player.current?.videoID == start.videoID { return player.togglePlay() }
        let seed = QueueItem(start)
        player.play([seed], from: "\(start.title) Radio", recording: .track(start))
        Task { await player.playRadio(from: seed) }
    }

    static func shuffle(_ tracks: [Track], on player: Player, source: String?, origin: ShelfItem? = nil) {
        guard let start = tracks.indices.randomElement() else { return }
        player.isShuffled = true
        player.play(tracks.map(QueueItem.init), startingAt: start, from: source,
                    recording: origin?.played(starting: tracks[start]))
    }
}

/// A shelf: its title (and See all), then songs as rows four high across pages, or cards in one scrolling row.
struct ShelfSection: View {
    let shelf: Shelf
    @Environment(Player.self) private var player

    var body: some View {
        let tracks = shelf.items.compactMap(\.track)
        VStack(alignment: .leading, spacing: 10) {
            header
            if !tracks.isEmpty, tracks.count == shelf.items.count, !tracks.contains(where: \.isVideo) {
                songPages(tracks)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(shelf.items) { item in
                            ShelfCard(item: item, shelfTracks: shelf.playsAlone ? [] : tracks,
                                      source: shelf.title,
                                      width: item.track?.isVideo == true ? 240 : 150)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .contentMargins(.horizontal, 16, for: .scrollContent)
            }
        }
    }

    @ViewBuilder private var header: some View {
        if let title = shelf.title {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.title2.bold()).lineLimit(1)
                Spacer()
                if let list = shelf.fullList {
                    NavigationLink("See All", value: Page.collection(list)).font(.subheadline)
                } else if let more = shelf.seeAll {
                    NavigationLink("See All", value: Page.browse(more.browseID, params: more.params, title: title))
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// Quick picks: songs four to a column, the columns paging across.
    private func songPages(_ tracks: [Track]) -> some View {
        let columns = stride(from: 0, to: tracks.count, by: 4).map { Array(tracks[$0..<min($0 + 4, tracks.count)]) }
        return ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 16) {
                ForEach(columns.indices, id: \.self) { n in
                    VStack(spacing: 8) {
                        ForEach(columns[n]) { track in
                            TrackRow(track: track) {
                                Playing.playRadio(from: track, on: player)
                            }
                        }
                    }
                    .containerRelativeFrame(.horizontal) { width, _ in width - 48 }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }
}

/// Why a page has nothing, with a way to try again.
struct LoadFailure: View {
    let title: LocalizedStringKey
    let error: String
    let retry: () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "wifi.exclamationmark")
        } description: {
            Text(error)
        } actions: {
            Button("Try Again") { Task { await retry() } }.buttonStyle(.bordered)
        }
    }
}
