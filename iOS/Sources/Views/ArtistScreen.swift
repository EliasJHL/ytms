import SwiftUI
import YTMKit

/// An artist or channel: their picture, audience, Shuffle, Radio and Subscribe, Top songs, then their shelves.
struct ArtistScreen: View {
    let browseID: String
    @State private var artist: ArtistPage?
    @State private var error: String?
    @State private var isSubscribed = false
    @State private var showsBio = false
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account

    var body: some View {
        ScrollView {
            if let artist {
                VStack(alignment: .leading, spacing: 28) {
                    hero(artist)
                    if let top = artist.topSongs {
                        topSongs(top, artist)
                    }
                    ForEach(artist.sections) { shelf in
                        ShelfSection(shelf: shelf)
                    }
                    if let bio = artist.bio, !bio.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("About").font(.title2.bold())
                            if let views = artist.views { Text(views).font(.subheadline).foregroundStyle(.secondary) }
                            Text(bio)
                                .font(.callout)
                                .lineLimit(showsBio ? nil : 4)
                                .onTapGesture { showsBio.toggle() }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .ignoresSafeArea(edges: .top)
        .pageStatus {
            if let error, artist == nil {
                LoadFailure(title: "Couldn't load this artist", error: error, retry: load)
            } else if artist == nil {
                ProgressView()
            }
        }
        .navigationTitle(artist?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .task(id: browseID) { await load() }
    }

    private func hero(_ artist: ArtistPage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Color.clear
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay {
                    ArtworkView(url: (artist.banner.isEmpty ? artist.portrait : artist.banner).url(atLeast: 1080))
                }
                .clipped()
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(artist.name).font(.largeTitle.weight(.heavy)).lineLimit(2)
                        if let line = audience(artist) {
                            Text(line).font(.subheadline.weight(.medium)).opacity(0.85)
                        }
                    }
                    .foregroundStyle(.white)
                    .shadow(radius: 8)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                }
            HStack(spacing: 10) {
                Button { Task { await play(artist, shuffled: true) } } label: {
                    Label("Shuffle", systemImage: "shuffle").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                if artist.radio != nil {
                    Button { startRadio(artist) } label: {
                        Label("Radio", systemImage: "dot.radiowaves.left.and.right").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                if account.isSignedIn, artist.channelID != nil {
                    Button(action: toggleSubscription) {
                        Text(isSubscribed ? "Subscribed" : "Subscribe").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(isSubscribed ? .secondary : .primary)
                }
            }
            .controlSize(.large)
            .fontWeight(.semibold)
            .padding(.horizontal, 16)
        }
    }

    private func topSongs(_ top: [Track], _ artist: ArtistPage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Top songs").font(.title2.bold())
                Spacer()
                if let all = artist.songsPlaylist {
                    NavigationLink("See All", value: Page.collection(all)).font(.subheadline)
                }
            }
            ForEach(top) { track in
                TrackRow(track: track) {
                    Playing.play(top, from: track, on: player, source: artist.name, origin: origin(artist))
                }
            }
        }
        .padding(.horizontal, 16)
    }

    /// "1.39M monthly audience · 113K subscribers", from whichever of the two YouTube Music gives.
    private func audience(_ artist: ArtistPage) -> String? {
        let parts = [artist.audience, artist.subscribers.map { "\($0) subscribers" }].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func origin(_ artist: ArtistPage) -> ShelfItem {
        .artist(ArtistCard(browseID: browseID, name: artist.name, subtitle: "Artist", thumbnails: artist.portrait))
    }

    /// Every song of theirs (Top songs' See All), else just the top ones, as the Mac's ArtistHero.
    private func play(_ artist: ArtistPage, shuffled: Bool) async {
        var tracks = artist.topSongs ?? []
        if let id = artist.songsPlaylist, let all = try? await ytm.collection(id).tracks, !all.isEmpty {
            tracks = all
        }
        guard !tracks.isEmpty else { return }
        if shuffled { player.isShuffled = true }
        player.play(tracks.map(QueueItem.init), startingAt: shuffled ? Int.random(in: tracks.indices) : 0,
                    from: artist.name, recording: origin(artist))
    }

    private func startRadio(_ artist: ArtistPage) {
        guard let id = artist.radio else { return }
        Task {
            guard let tracks = try? await ytm.radio(playlistID: id), !tracks.isEmpty else { return }
            let mix = tracks.map(QueueItem.init), source = "\(artist.name) Radio"
            if player.isPlaying {
                player.playAfterCurrent(mix, from: source, recording: origin(artist))
            } else {
                player.play(mix, from: source, recording: origin(artist))
            }
        }
    }

    /// The button changes at once, and back if YouTube refuses.
    private func toggleSubscription() {
        guard let channelID = artist?.channelID else { return }
        let subscribe = !isSubscribed
        isSubscribed = subscribe
        Task {
            do {
                try await ytm.subscribe(channelID, subscribe)
            } catch {
                isSubscribed = !subscribe
                account.fail(subscribe ? "Couldn't subscribe" : "Couldn't unsubscribe", error)
            }
        }
    }

    private func load() async {
        error = nil
        do {
            let page = try await ytm.artist(browseID)
            artist = page
            isSubscribed = page.isSubscribed
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}
