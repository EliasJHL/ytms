import SwiftUI
import YTMKit

// The iPhone's versions of the Mac views that the shared ones (Now Playing's Related and Comments) are built
// from: same names and the same arguments, so those files compile here unchanged.

/// The Mac's CardView: a square cover (round for an artist) filling its column, the title and subtitle under it.
struct CardView: View {
    let item: ShelfItem
    var size: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { ArtworkView(url: item.thumbnails.url(atLeast: 300)) }
                .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 8)))
            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(item.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(width: size)
    }
}

/// The Mac's TrackActions: a song's menu on a long press; its plays are `Playing`'s.
struct TrackActions: ViewModifier {
    let tracks: [Track]
    let start: Track

    func body(content: Content) -> some View {
        content.contextMenu { SongMenu(track: start) }
    }

    @MainActor
    static func play(_ tracks: [Track], from start: Track, on player: Player, source: String? = nil,
                     origin: ShelfItem? = nil) {
        Playing.play(tracks, from: start, on: player, source: source, origin: origin)
    }
}

/// The Mac's PageLink: opens the card's album, playlist or artist, Now Playing stepping aside for it.
struct PageLink<Label: View>: View {
    let item: ShelfItem
    @ViewBuilder let label: Label
    @Environment(Router.self) private var router

    var body: some View {
        Button { if let page = item.destination { router.open(page) } } label: { label }
            .buttonStyle(.plain)
    }
}

/// A comment's words: four lines, then Read More. A time in them ("2:42") plays the song from there, as on the Mac.
// ponytail: YouTube's own emoji (":elbowcough:") stay as their text; draw them as the Mac does if they show up a lot.
struct CommentText: View {
    let text: String
    var times: [Comment.Time] = []
    var emojis: [String: URL] = [:]
    @Environment(Player.self) private var player
    @State private var isExpanded = false

    var body: some View {
        let isLong = text.count > 180 || text.count(where: \.isNewline) > 3
        VStack(alignment: .leading, spacing: 2) {
            Text(words)
                .font(.subheadline)
                .lineLimit(isExpanded ? nil : 4)
                .textSelection(.enabled)
                .environment(\.openURL, OpenURLAction { url in
                    guard url.scheme == "ytms-seek", let seconds = Double(url.absoluteString.dropFirst(10)) else {
                        return .systemAction
                    }
                    player.play(at: seconds)
                    return .handled
                })
            if isLong {
                Button(isExpanded ? "Show Less" : "Read More") { isExpanded.toggle() }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// The text, each time for the song playing a link to its second.
    private var words: AttributedString {
        var words = AttributedString(text)
        for time in times where time.videoID == player.current?.videoID {
            guard let range = Range(time.range, in: words),
                  let url = URL(string: "ytms-seek:\(time.seconds)") else { continue }
            words[range].link = url
        }
        return words
    }
}
