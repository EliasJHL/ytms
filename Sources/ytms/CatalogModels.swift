import Foundation
import YTMKit

/// The one YouTube Music client the app shares; in Restricted Mode from its first request when
/// Settings › Account has it on.
let ytm = YTMClient(restrictedMode: UserDefaults.standard.bool(forKey: "restrictedMode"))

extension [Thumbnail] {
    /// The smallest thumbnail at least `pixels` wide, else the largest there is.
    func url(atLeast pixels: Int) -> URL? {
        let sorted = self.sorted { $0.width < $1.width }
        return (sorted.first { $0.width >= pixels } ?? sorted.last)?.url
    }
}

extension QueueItem {
    init(_ track: Track) {
        self.init(videoID: track.videoID, title: track.title,
                  artist: track.artists.map(\.name).joined(separator: ", "),
                  artistID: track.artists.lazy.compactMap(\.browseID).first,
                  albumID: track.album?.browseID, album: track.album?.name,
                  artworkURL: track.thumbnails.url(atLeast: 120),
                  duration: track.duration, isVideo: track.isVideo)
    }
}

extension Track {
    /// A queued song as a track, as far as the queue knows it: for dragging the one that's playing.
    init(_ item: QueueItem) {
        self.init(videoID: item.videoID, title: item.title,
                  artists: [BrowseLink(name: item.artist, browseID: item.artistID)],
                  album: item.album.map { BrowseLink(name: $0, browseID: item.albumID) }, duration: item.duration,
                  thumbnails: item.artworkURL.map { [Thumbnail(url: $0, width: 120, height: 120)] } ?? [],
                  isExplicit: false, isVideo: item.isVideo)
    }
}

// The iPhone app links YTMKit from the package, a module of another package to it.
#if SWIFT_PACKAGE
extension ShelfItem: Identifiable {}
#else
extension ShelfItem: @retroactive Identifiable {}
#endif

extension ShelfItem {
    public var id: String {
        switch self {
        case .track(let t): "t" + t.videoID
        case .album(let a): "a" + a.browseID
        case .playlist(let p): "p" + p.browseID
        case .artist(let a): "r" + a.browseID
        case .button(let b): "b" + b.browseID + (b.params ?? "")
        }
    }

    var track: Track? { if case .track(let t) = self { t } else { nil } }

    /// What Recently played keeps for a play from here that starts with `start`: from an album, the
    /// song, which is what you'd come back for; a playlist or an artist itself.
    func played(starting start: Track) -> ShelfItem {
        if case .album = self { .track(start) } else { self }
    }

    var title: String {
        switch self {
        case .track(let t): t.title
        case .album(let a): a.title
        case .playlist(let p): p.title
        case .artist(let a): a.name
        case .button(let b): b.title
        }
    }

    var subtitle: String {
        switch self {
        case .track(let t): t.note ?? t.artists.map(\.name).joined(separator: ", ")
        case .album(let a): a.subtitle
        case .playlist(let p): p.subtitle
        case .artist(let a): a.subtitle
        case .button: ""
        }
    }

    var thumbnails: [Thumbnail] {
        switch self {
        case .track(let t): t.thumbnails
        case .album(let a): a.thumbnails
        case .playlist(let p): p.thumbnails
        case .artist(let a): a.thumbnails
        case .button: []
        }
    }

    var isArtist: Bool { if case .artist = self { true } else { false } }
    var button: BrowseButton? { if case .button(let b) = self { b } else { nil } }
}

extension Shelf {
    /// The playlist (`VL…`) of everything the shelf has, which its See all opens; nil where it only
    /// unfolds what's here. YouTube Music's discography and grid pages aren't supported yet.
    var fullList: String? {
        guard let id = seeAll?.browseID, id.hasPrefix("VL") else { return nil }
        return id
    }

    // ponytail: told by See all, not by each link's playlistId; read the links if a shelf ever disagrees.
    /// Videos that YouTube Music plays one at a time, with their radio after (Autoplay), as their links carry no
    /// list: a channel's Videos, Live performances, Latest episodes. An artist's Videos, with a playlist of all of
    /// them, play as that list.
    var playsAlone: Bool { fullList == nil }
}

extension ArtistPage {
    /// Top songs: the page's first shelf, when it's songs (not videos, nor a podcast's episodes).
    var topSongs: [Track]? {
        guard let first = shelves.first, first.items.allSatisfy({ $0.track != nil && $0.track?.note == nil }),
              !first.items.allSatisfy({ $0.track?.isVideo == true }) else { return nil }
        return first.items.compactMap(\.track)
    }

    /// The shelves under the head in YouTube Music's order, but for Videos: first under Top songs (the newest
    /// beside them), else second, after a channel's Latest episodes. Top songs aren't among them.
    var sections: [Shelf] {
        let top = topSongs != nil ? shelves.first?.id : nil
        var rest = shelves.filter { $0.id != top && $0.id != videos?.id }
        if let videos { rest.insert(videos, at: top != nil ? 0 : min(1, rest.count)) }
        return rest
    }

    /// Their first shelf of videos only ("Videos", "Live performances"), not a podcast's episodes.
    var videos: Shelf? {
        shelves.first { $0.items.allSatisfy { $0.track?.isVideo == true && $0.track?.note == nil } }
    }
}
