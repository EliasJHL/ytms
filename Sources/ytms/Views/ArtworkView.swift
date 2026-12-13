import SwiftUI

/// "1:23" for a number of seconds, "7:15:00" past an hour (DJ sets).
func timeText(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
    return Duration.seconds(Int(seconds)).formatted(.time(pattern: pattern))
}

/// Album art, or a neutral tile while it loads.
struct ArtworkView: View {
    let url: URL?
    /// Shown while `url` loads or if it fails: the size YouTube gave, when `url` asks for a bigger one.
    var fallback: URL?
    /// Kept here once loaded: `Covers` may let it go.
    @State private var loaded: (url: URL, image: CGImage)?

    var body: some View {
        let source = url?.unboxed
        // A cover already decoded shows at once, without a frame of placeholder.
        let image = source.flatMap { loaded?.url == $0 ? loaded?.image : Covers.cached($0) }
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else if let fallback {   // loading, or there's no bigger one: the size YouTube gave, likely cached
                ArtworkView(url: fallback)
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .task(id: source) { await load(source) }
        .accessibilityHidden(true)
    }

    private func load(_ source: URL?) async {
        guard let source, let image = await Covers.image(for: source) else { return }
        loaded = (source, image)
    }
}
