import SwiftUI
import YTMKit

/// An artist's page, as in the design: their picture over a blur of their banner with Play and
/// Shuffle, Top songs beside their latest video with the next ones under, then their albums, singles,
/// and who fans also like. A channel's page has its banner as it is and no Play (`ChannelHero`).
struct ArtistView: View {
    let browseID: String
    @State private var artist: ArtistPage?
    @State private var error: String?
    @State private var columns = 6
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(\.page) private var page

    var body: some View {
        ScrollView {
            if let artist {
                // Not lazy: a page of a few shelves, as Search's. A lazy stack round the shelves' lazy grids can
                // relay itself out without end (Search did, for "argy").
                VStack(alignment: .leading, spacing: 28) {
                    if artist.isChannel {
                        ChannelHero(artist: artist, browseID: browseID)
                    } else {
                        ArtistHero(artist: artist, browseID: browseID)
                    }
                    if let top = artist.topSongs {
                        HStack(alignment: .top, spacing: 28) {
                            ArtistTopSongs(tracks: top, allSongs: artist.songsPlaylist, source: artist.name)
                            if let shelf = artist.videos {
                                LatestVideo(videos: shelf.items.compactMap(\.track), source: artist.name,
                                            startsRadio: shelf.playsAlone)
                                    .frame(width: 400)
                            }
                        }
                    }
                    ForEach(artist.sections) { shelf in
                        if shelf.id == artist.videos?.id {
                            ArtistVideos(shelf: shelf, source: artist.name, besideSongs: artist.topSongs != nil)
                        } else {
                            let videos = shelf.items.allSatisfy { $0.track?.isVideo == true }
                            ShelfView(shelf: shelf, columns: columns, startsRadio: videos && shelf.playsAlone,
                                      wide: videos)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)   // the width a lazy stack took: the columns go by it
                .padding(.horizontal, 4)
                .padding(.bottom, 24)
            }
        }
        .shelfColumns($columns)
        .pageStatus {
            if let error {
                ContentUnavailableView("Couldn't load this artist", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if artist == nil {
                ProgressView()
            }
        }
        .navigationTitle(artist?.name ?? "")
        .environment(\.playOrigin, artist.map {
            .artist(ArtistCard(browseID: browseID, name: $0.name, subtitle: $0.isChannel ? "Channel" : "Artist",
                               thumbnails: $0.portrait.isEmpty ? $0.banner : $0.portrait))
        })
        .task(id: browseID) { await load() }
    }

    private func load() async {
        error = nil
        do {
            artist = try await ytm.artist(browseID)
        } catch YTMError.gone {
            GonePage(player: player, account: account, page: page).leave(browseID)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
