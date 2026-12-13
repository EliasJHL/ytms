import AppIntents
import SwiftUI
import WidgetKit
#if canImport(WidgetShared)
import WidgetShared   // the iPhone app compiles WidgetShared's files in with its own
#endif

/// The widget: the playing song in its size's layout, or Nothing playing. In full colour it sits on
/// the song's cover, blurred; with an app in front, macOS drops that background and draws the rest
/// in its own style, the red parts (`widgetAccentable`) as its accent.
struct NowPlayingView: View {
    let snapshot: WidgetSnapshot
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .foregroundStyle(.white)
            .containerBackground(for: .widget) { Backdrop(cover: snapshot.song?.cover) }
    }

    @ViewBuilder private var content: some View {
        if let song = snapshot.song {
            switch family {
            case .systemSmall: SmallPlayer(song: song, isPlaying: snapshot.isPlaying)
            case .systemLarge: LargePlayer(snapshot: snapshot, song: song)
            default: MediumPlayer(snapshot: snapshot, song: song)
            }
        } else {
            NothingPlaying(isSmall: family == .systemSmall)
        }
    }
}

/// Small: the cover and Play or Pause over the song. A click anywhere else opens ytms.
struct SmallPlayer: View {
    let song: WidgetSnapshot.Song
    let isPlaying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Cover(file: song.cover)
                    .frame(width: 64, height: 64)
                    .clipShape(.rect(cornerRadius: 10))
                Spacer(minLength: 0)
                Button(intent: TogglePlayIntent()) {
                    Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 18))
                        .frame(width: 36, height: 36)
                        .background(.white.opacity(0.2), in: .circle)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            StatusHeader(isPlaying: isPlaying)
            SongTitle(song: song, isCompact: true)
                .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Medium: the cover beside the song, its bar and times, and Previous, Play or Pause, Next.
struct MediumPlayer: View {
    let snapshot: WidgetSnapshot
    let song: WidgetSnapshot.Song

    var body: some View {
        HStack(spacing: 14) {
            SquareCover(file: song.cover, cornerRadius: 12)
            VStack(alignment: .leading, spacing: 0) {
                StatusHeader(isPlaying: snapshot.isPlaying)
                SongTitle(song: song)
                    .padding(.top, 4)
                Spacer(minLength: 0)
                PlaybackBar(snapshot: snapshot)
                Transport(isPlaying: snapshot.isPlaying)
            }
        }
    }
}

/// Large: Medium's player with a Like button (signed in), over the next four songs.
struct LargePlayer: View {
    let snapshot: WidgetSnapshot
    let song: WidgetSnapshot.Song

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Cover(file: song.cover)
                    .frame(width: 132, height: 132)
                    .clipShape(.rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        StatusHeader(isPlaying: snapshot.isPlaying)
                        Spacer(minLength: 0)
                        if let isLiked = snapshot.isLiked { LikeButton(isLiked: isLiked) }
                    }
                    .frame(height: 22)
                    .padding(.top, -4)
                    SongTitle(song: song)
                        .padding(.top, 2)
                    Spacer(minLength: 0)
                    PlaybackBar(snapshot: snapshot)
                    Transport(isPlaying: snapshot.isPlaying)
                }
            }
            .frame(height: 132)
            if !snapshot.upNext.isEmpty {
                Rectangle()
                    .fill(.white.opacity(0.22))
                    .frame(height: 0.5)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                Text("Up Next")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.bottom, 4)
                // As many as fit: the large widget is shorter on some Macs than on others.
                ViewThatFits(in: .vertical) {
                    rows(4)
                    rows(3)
                    rows(2)
                    rows(1)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func rows(_ count: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(snapshot.upNext.prefix(count), id: \.id) { UpNextRow(song: $0) }
        }
    }
}

/// An Up Next song; a click plays it.
struct UpNextRow: View {
    let song: WidgetSnapshot.Song

    var body: some View {
        Button(intent: PlayQueuedIntent(id: song.id)) {
            HStack(spacing: 10) {
                Cover(file: song.cover)
                    .frame(width: 32, height: 32)
                    .clipShape(.rect(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title)
                        .font(.system(size: 13, weight: .medium))
                    Text(song.artist)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if let duration = song.duration {
                    Text(Duration.seconds(duration), format: .time(pattern: .minuteSecond))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(height: 42)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Nothing playing: the app's mark, a line of help where there's room, and Open ytms. That's a label,
/// not a link: a click anywhere on a widget opens its app.
struct NothingPlaying: View {
    let isSmall: Bool

    var body: some View {
        if isSmall {
            VStack(alignment: .leading, spacing: 0) {
                MarkTile(mark: 24)
                    .frame(width: 56, height: 56)
                Spacer(minLength: 0)
                Text("Nothing playing")
                    .font(.system(size: 13, weight: .semibold))
                OpenLabel(isSmall: true)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 14) {
                MarkTile(mark: 44)
                    .aspectRatio(1, contentMode: .fit)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nothing playing")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Play a song in ytms and it shows up here, with its controls.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer(minLength: 0)
                    OpenLabel(isSmall: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
