import AppIntents
import SwiftUI
import WidgetKit
#if canImport(WidgetShared)
import WidgetShared   // the iPhone app compiles WidgetShared's files in with its own
#endif

/// "Now Playing" in red after three bars while it plays; "Paused" in grey.
struct StatusHeader: View {
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 5) {
            if isPlaying {
                HStack(alignment: .bottom, spacing: 1.3) {
                    ForEach([5.5, 9, 7], id: \.self) { RoundedRectangle(cornerRadius: 1).frame(width: 2.2, height: $0) }
                }
                .frame(height: 11, alignment: .bottom)
                .accessibilityHidden(true)
            }
            Text(isPlaying ? "Now Playing" : "Paused")
        }
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(isPlaying ? Color.red : .white.opacity(0.6))
        .widgetAccentable()
    }
}

/// The song's title over its artist, a line each.
struct SongTitle: View {
    let song: WidgetSnapshot.Song
    var isCompact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(song.title)
                .font(.system(size: isCompact ? 13 : 15, weight: .semibold))
            Text(song.artist)
                .font(.system(size: isCompact ? 12 : 13))
                .foregroundStyle(.white.opacity(0.7))
        }
        .lineLimit(1)
    }
}

/// The bar, with the time played and the time left under it. Playing, they run on their own between
/// reloads; paused, they stand where it stopped. A live stream's sits full over LIVE. Left out for a song
/// of unknown length.
struct PlaybackBar: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        if snapshot.isLive == true {
            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: 1)
                    .progressViewStyle(.linear)
                    .tint(.white)
                LiveTag()
            }
        } else if snapshot.duration > 0 {
            let range = snapshot.start...snapshot.start.addingTimeInterval(snapshot.duration)
            let stopped = snapshot.isPlaying ? nil : snapshot.date
            VStack(spacing: 4) {
                if snapshot.isPlaying {
                    ProgressView(timerInterval: range, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                } else {
                    ProgressView(value: min(snapshot.position, snapshot.duration), total: snapshot.duration)
                }
                // Timer text can take the whole width, so each gets its half rather than a Spacer.
                HStack(spacing: 0) {
                    Text(timerInterval: range, pauseTime: stopped, countsDown: false)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("-\(timerInterval: range, pauseTime: stopped, countsDown: true)")
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.65))
            }
            .progressViewStyle(.linear)
            .tint(.white)
        }
    }
}

/// Previous, Play or Pause, and Next, spread across the width.
struct Transport: View {
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 0) {
            control(PreviousTrackIntent(), "Previous", symbol: "backward.fill", size: 20)
            control(TogglePlayIntent(), isPlaying ? "Pause" : "Play",
                    symbol: isPlaying ? "pause.fill" : "play.fill", size: 28)
            control(NextTrackIntent(), "Next", symbol: "forward.fill", size: 20)
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .padding([.horizontal, .bottom], -6)
    }

    private func control(_ intent: some AppIntent, _ title: LocalizedStringKey, symbol: String,
                         size: CGFloat) -> some View {
        Button(intent: intent) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: size))
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(.rect)
        }
    }
}

/// Like, a thumb that's filled and red once the song is liked.
struct LikeButton: View {
    let isLiked: Bool

    var body: some View {
        Button(intent: ToggleLikeIntent()) {
            Label("Like", systemImage: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                .labelStyle(.iconOnly)
                .font(.system(size: 16))
                .foregroundStyle(isLiked ? Color.red : .white)
                .frame(width: 28, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .widgetAccentable(isLiked)
        .accessibilityAddTraits(isLiked ? .isSelected : [])
        .padding(.trailing, -6)
    }
}

/// A cover ytms saved; a faint square until it's there. Where macOS tints widgets it keeps the
/// picture, desaturated, rather than drawing it as one flat shape.
struct Cover: View {
    let file: String?

    var body: some View {
        if let image = coverImage(file) {
            Image(platformImage: image)
                .resizable()
                .widgetAccentedRenderingMode(.desaturated)
                .scaledToFill()
                .accessibilityHidden(true)
        } else {
            Rectangle().fill(.white.opacity(0.08))
        }
    }
}

/// Full colour, the widget's background: the song's cover, blurred and darkened; dark grey without one.
struct Backdrop: View {
    let cover: String?

    var body: some View {
        if let image = coverImage(cover) {
            Image(platformImage: image)
                .resizable()
                .scaledToFill()
                .blur(radius: 32, opaque: true)
                .saturation(1.5)
                .overlay(.black.opacity(0.5))
        } else {
            LinearGradient(colors: [Color(red: 0.19, green: 0.19, blue: 0.21),
                                    Color(red: 0.15, green: 0.15, blue: 0.16)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

#if os(macOS)
private func coverImage(_ file: String?) -> NSImage? {
    file.flatMap { NSImage(contentsOf: WidgetSnapshot.folder.appending(path: $0)) }
}

private extension Image {
    init(platformImage: NSImage) { self.init(nsImage: platformImage) }
}
#else
private func coverImage(_ file: String?) -> UIImage? {
    file.flatMap { UIImage(contentsOfFile: WidgetSnapshot.folder.appending(path: $0).path) }
}

private extension Image {
    init(platformImage: UIImage) { self.init(uiImage: platformImage) }
}
#endif

/// The app's mark on a faint tile the size it's given, standing in for a cover while nothing plays.
struct MarkTile: View {
    let mark: Double

    var body: some View {
        AppMarkShape()
            .stroke(.white.opacity(0.35), style: StrokeStyle(lineWidth: mark / 11, lineCap: .round, lineJoin: .round))
            .frame(width: mark, height: mark)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: mark > 30 ? 12 : 10))
            .accessibilityHidden(true)
    }
}

/// A cover as tall as the space it has, and as wide: macOS's widgets are different sizes on different Macs.
struct SquareCover: View {
    let file: String?
    let cornerRadius: Double

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { Cover(file: file) }
            .clipShape(.rect(cornerRadius: cornerRadius))
    }
}

/// The mark from the app icon, two songs flowing into one, on the 24-point grid the menu bar's
/// `AppMark` draws it on.
struct AppMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = rect.width / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        }
        var path = Path()
        path.move(to: point(18.7, 4))
        path.addCurve(to: point(12, 15.3), control1: point(18.7, 9.8), control2: point(12, 10.3))
        path.move(to: point(5.3, 4))
        path.addCurve(to: point(12, 15.3), control1: point(5.3, 9.8), control2: point(12, 10.3))
        path.addLine(to: point(12, 20))
        return path
    }
}

/// "Open ytms", as a button would look.
struct OpenLabel: View {
    let isSmall: Bool

    var body: some View {
        Text("Open ytms")
            .font(.system(size: isSmall ? 12 : 13, weight: .medium))
            .padding(.horizontal, isSmall ? 12 : 14)
            .frame(height: isSmall ? 26 : 28)
            .background(.white.opacity(0.16), in: .capsule)
    }
}
