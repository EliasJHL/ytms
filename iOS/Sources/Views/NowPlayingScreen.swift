import AVKit
import MediaPlayer
import SwiftUI
import YTMKit

/// The song playing, under the tab bar: cover, title, play and next. A tap opens Now Playing.
struct MiniPlayer: View {
    @Environment(Player.self) private var player
    @Environment(Router.self) private var router

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: player.current?.artworkURL)
                .frame(width: 36, height: 36)
                .clipShape(.rect(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 0) {
                Text(player.current?.title ?? "Not Playing").font(.subheadline.weight(.semibold)).lineLimit(1)
                if let artist = player.current?.artist {
                    Text(artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                   action: player.togglePlay)
                .contentTransition(.symbolEffect(.replace))
                .disabled(player.current == nil)
            Button("Next", systemImage: "forward.fill", action: player.next)
                .disabled(player.upNext == nil)
        }
        .labelStyle(.iconOnly)
        .font(.title3)
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .contentShape(.rect)
        .onTapGesture { if player.current != nil { router.showsNowPlaying = true } }
        .accessibilityAction(named: "Open Now Playing") { router.showsNowPlaying = true }
    }
}

/// Now Playing, full screen: the cover (or the lyrics, or Up Next), the song, the playhead, the controls.
struct NowPlayingScreen: View {
    enum Panel { case cover, lyrics, queue, related, comments }

    @State private var panel = Panel.cover
    /// How far it's pulled down: past 120 pt, it closes, as Music's does.
    @State private var pull: CGFloat = 0
    @State private var extras = SongExtras()
    @State private var comments = SongComments()
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            Capsule().fill(.secondary).frame(width: 40, height: 5).padding(.top, 8)
                .accessibilityHidden(true)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) { SleepTimerButton().padding(.top, 8) }
            Group {
                switch panel {
                case .cover: cover
                case .lyrics: LyricsPanel(extras: extras).environment(\.colorScheme, .dark)
                case .queue: QueuePanel()
                case .related: RelatedPanel(extras: extras)
                case .comments: CommentsPanel(extras: extras, comments: comments)
                }
            }
            .frame(maxHeight: .infinity)
            if let song = player.current {
                songInfo(song)
                Scrubber()
                transport
                bottomRow
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .foregroundStyle(.white)
        .background { backdrop }
        .environment(\.colorScheme, .dark)
        .offset(y: pull)
        .gesture(
            DragGesture(minimumDistance: 20)
                .onChanged { pull = max(0, $0.translation.height) }
                .onEnded { drag in
                    if drag.translation.height > 120 || drag.predictedEndTranslation.height > 400 {
                        dismiss()
                    } else {
                        withAnimation(.spring) { pull = 0 }
                    }
                },
            isEnabled: panel == .cover
        )
        .accessibilityAction(.escape) { dismiss() }
        .onChange(of: player.current == nil) { _, gone in if gone { dismiss() } }
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "ytmsPanel") {
            case "lyrics": panel = .lyrics
            case "queue": panel = .queue
            case "related": panel = .related
            case "comments": panel = .comments
            default: break
            }
        }
        #endif
    }

    /// The cover, blurred huge behind everything.
    private var backdrop: some View {
        Color.black
            .overlay {
                ArtworkView(url: player.current?.artworkURL?.artwork(size: 200))
                    .scaleEffect(1.6)
                    .blur(radius: 60)
                    .opacity(0.7)
            }
            .overlay { Color.black.opacity(0.25) }
            .clipped()
            .ignoresSafeArea()
    }

    /// A song's square cover, or a video's whole 16:9 picture. Bounded by Color.clear: a filled image draws past
    /// its own frame, and a 16:9 one asked to fill a square pushed the whole screen out past its sides.
    private var cover: some View {
        Color.clear
            .aspectRatio(player.current?.isVideo == true ? 16 / 9 : 1, contentMode: .fit)
            .overlay {
                ArtworkView(url: player.current?.artworkURL?.artwork(size: 1200), fallback: player.current?.artworkURL)
            }
            .clipShape(.rect(cornerRadius: 14))
            .shadow(color: .black.opacity(0.4), radius: 24, y: 12)
            .scaleEffect(player.isPlaying ? 1 : 0.86)
            .animation(.spring(duration: 0.45, bounce: 0.3), value: player.isPlaying)
            .frame(maxHeight: .infinity)
    }

    private func songInfo(_ song: QueueItem) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).font(.title3.bold()).lineLimit(1)
                Button(song.artist) {
                    if let id = song.artistID { router.open(.artist(id)) }
                }
                .font(.body)
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
                .disabled(song.artistID == nil)
            }
            Spacer(minLength: 0)
            if account.isSignedIn {
                let liked = account.likedIDs.contains(song.videoID)
                Button(liked ? "Unlike" : "Like", systemImage: liked ? "heart.fill" : "heart") {
                    Task { await account.setLiked(!liked, videoID: song.videoID) }
                }
                .labelStyle(.iconOnly)
                .font(.title2)
                .symbolEffect(.bounce, value: liked)
            }
            Menu {
                SongMenu(track: Track(song))
            } label: {
                Image(systemName: "ellipsis.circle.fill").font(.title2).symbolRenderingMode(.hierarchical)
            }
            .accessibilityLabel("More")
        }
        .buttonStyle(.plain)
    }

    private var transport: some View {
        HStack {
            Button("Shuffle", systemImage: "shuffle") { player.isShuffled.toggle() }
                .foregroundStyle(player.isShuffled ? .white : .white.opacity(0.45))
                .font(.title3)
            Spacer()
            Button("Previous", systemImage: "backward.fill", action: player.previous)
                .font(.system(size: 32))
            Spacer()
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                   action: player.togglePlay)
                .font(.system(size: 52))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 70)
            Spacer()
            Button("Next", systemImage: "forward.fill", action: player.next)
                .font(.system(size: 32))
                .disabled(player.upNext == nil)
            Spacer()
            Button("Repeat", systemImage: "repeat") { player.repeatAll.toggle() }
                .foregroundStyle(player.repeatAll ? .white : .white.opacity(0.45))
                .font(.title3)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
    }

    private var bottomRow: some View {
        VStack(spacing: 14) {
            VolumeSlider().frame(height: 34)
            HStack {
                panelButton(.lyrics, "Lyrics", "quote.bubble")
                Spacer()
                panelButton(.comments, "Comments", "text.bubble")
                Spacer()
                RoutePicker().frame(width: 44, height: 44)
                Spacer()
                panelButton(.related, "Related", "square.grid.2x2")
                Spacer()
                panelButton(.queue, "Up Next", "list.bullet")
            }
            .font(.title3)
        }
    }

    private func panelButton(_ which: Panel, _ title: LocalizedStringKey, _ icon: String) -> some View {
        Button(title, systemImage: icon) {
            withAnimation(.snappy) { panel = panel == which ? .cover : which }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .frame(width: 44, height: 44)
        .background(panel == which ? AnyShapeStyle(.white.opacity(0.2)) : AnyShapeStyle(.clear), in: .circle)
    }
}

/// The playhead: drag to seek, with the time either side. A live stream has none.
private struct Scrubber: View {
    @Environment(Player.self) private var player
    @State private var dragging: Double?

    var body: some View {
        VStack(spacing: 4) {
            if player.isLive {
                Label("Live", systemImage: "dot.radiowaves.left.and.right")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Slider(value: Binding { dragging ?? player.position } set: { dragging = $0 },
                       in: 0...max(player.duration, 1)) { editing in
                    if !editing, let to = dragging {
                        player.seek(to: to)
                        dragging = nil
                    }
                }
                .tint(.white)
                HStack {
                    Text(timeText(dragging ?? player.position))
                    Spacer()
                    Text("-" + timeText(max(0, player.duration - (dragging ?? player.position))))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
}

/// Up Next: what plays after this song, to reorder, take out, or skip to; Autoplay's songs at the end.
private struct QueuePanel: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        let base = (player.index ?? -1) + 1
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Up Next").font(.headline)
                if let source = player.source {
                    Text("· \(source)").font(.subheadline).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                }
                Spacer()
                Toggle("Autoplay", isOn: $player.autoplay)
                    .toggleStyle(.button)
                    .font(.subheadline)
            }
            List {
                ForEach(Array(player.queue.enumerated().dropFirst(base)), id: \.element.id) { i, item in
                    HStack(spacing: 10) {
                        ArtworkView(url: item.artworkURL)
                            .frame(width: 40, height: 40)
                            .clipShape(.rect(cornerRadius: 5))
                        VStack(alignment: .leading) {
                            Text(item.title).lineLimit(1)
                            Text(item.artist).font(.caption).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if item.isAutoplay {
                            Image(systemName: "infinity").font(.caption).foregroundStyle(.white.opacity(0.5))
                        }
                    }
                    .contentShape(.rect)
                    .onTapGesture { player.start(i) }
                    .listRowBackground(Color.clear)
                }
                .onMove { from, to in
                    player.move(fromOffsets: IndexSet(from.map { $0 + base }), toOffset: to + base)
                }
                .onDelete { offsets in
                    player.remove(atOffsets: IndexSet(offsets.map { $0 + base }))
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if player.queue.count <= base {
                    ContentUnavailableView("Nothing up next", systemImage: "list.bullet",
                                           description: Text(player.autoplay ? "Autoplay adds similar songs." : ""))
                }
            }
        }
    }
}

/// The system's volume slider: the hardware volume, as Control Center's.
private struct VolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.tintColor = .white
        return view
    }

    func updateUIView(_ view: MPVolumeView, context: Context) {}
}

/// AirPlay and Bluetooth: where the sound goes.
private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .white
        picker.activeTintColor = .systemPink
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

/// The sleep timer: a length to pause after, the time left on the moon once it's set.
private struct SleepTimerButton: View {
    @Environment(SleepTimer.self) private var timer

    var body: some View {
        @Bindable var timer = timer
        Menu {
            Picker("Sleep Timer", selection: $timer.minutes) {
                Text("Off").tag(0)
                ForEach(SleepTimer.choices, id: \.self) { minutes in
                    Text(Duration.seconds(minutes * 60), format: .units(allowed: [.hours, .minutes], width: .wide))
                        .tag(minutes)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: timer.ends == nil ? "moon.zzz" : "moon.zzz.fill")
                if let ends = timer.ends {
                    let now = Date.now
                    Text(timerInterval: now...max(now, ends), countsDown: true)
                        .font(.caption.monospacedDigit())
                }
            }
            .padding(8)
            .contentShape(.rect)
        }
        .accessibilityLabel("Sleep Timer")
    }
}
