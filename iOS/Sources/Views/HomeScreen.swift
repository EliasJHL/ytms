import SwiftUI
import YTMKit

/// Home, as the Mac's: mood chips, Recently played, then the feed's shelves, more as you reach the end.
struct HomeScreen: View {
    @State private var chips: [MoodChip] = []
    @State private var chip: MoodChip?
    @State private var shelves: [Shelf] = []
    @State private var continuation: String?
    @State private var error: String?
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if !chips.isEmpty { chipRow }
                if chip == nil, !player.recent.items.isEmpty {
                    ShelfSection(shelf: Shelf(title: "Recently played", items: player.recent.items))
                }
                ForEach(shelves) { shelf in
                    ShelfSection(shelf: shelf)
                        .task { if shelf.id == shelves.last?.id { await loadMore() } }
                }
            }
            .padding(.vertical, 8)
        }
        .pageStatus {
            if shelves.isEmpty {
                if let error {
                    LoadFailure(title: "Couldn't load Home", error: error, retry: load)
                } else if player.recent.items.isEmpty || chip != nil {
                    ProgressView()
                }
            }
        }
        .refreshable { await load() }
        .navigationTitle(chip?.title ?? greeting)
        .toolbar { AccountToolbarItem() }
        .task(id: TaskKey(chip: chip, identity: account.identity)) { await load() }
    }

    private struct TaskKey: Hashable {
        let chip: MoodChip?
        let identity: Identity?
    }

    private var chipRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(chips, id: \.params) { item in
                    let on = chip == item
                    Button(item.title) { chip = on ? nil : item }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(on ? .primary : .secondary)
                        .fontWeight(on ? .semibold : .regular)
                }
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    private func load() async {
        error = nil
        do {
            let page = try await ytm.home(chip: chip)
            if chip == nil { chips = page.chips }
            shelves = page.shelves
            continuation = page.continuation
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let token = continuation else { return }
        continuation = nil
        do {
            let page = try await ytm.home(continuation: token)
            shelves += page.shelves
            continuation = page.continuation
        } catch {
            continuation = token   // tried again when the last shelf next appears
        }
    }
}

/// The account's picture, top right on the first page of each tab: it opens Settings.
struct AccountToolbarItem: ToolbarContent {
    @Environment(Account.self) private var account

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: Page.settings) {
                if let photo = account.current?.photo {
                    ArtworkView(url: photo.artwork(size: 88))
                        .frame(width: 30, height: 30)
                        .clipShape(.circle)
                } else {
                    Image(systemName: "person.crop.circle")
                }
            }
            .accessibilityLabel("Settings")
        }
    }
}

/// Explore, and the pages its buttons open (New releases, Charts, Moods & genres, one mood).
struct BrowseScreen: View {
    let browseID: String
    var params: String?
    var title: String?
    @State private var page: BrowsePage?
    @State private var error: String?
    @Environment(Player.self) private var player

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                ForEach(page?.shelves ?? []) { shelf in
                    if shelf.items.allSatisfy({ $0.button != nil }) {
                        buttons(shelf)
                    } else if shelf.items.allSatisfy({ $0.track != nil }), shelf.items.count > 8 {
                        chart(shelf)
                    } else {
                        ShelfSection(shelf: shelf)
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .pageStatus {
            if let error {
                LoadFailure(title: "Couldn't load this page", error: error, retry: load)
            } else if page == nil {
                ProgressView()
            } else if page?.shelves.isEmpty == true {
                ContentUnavailableView("Nothing here yet", systemImage: "music.note")
            }
        }
        .navigationTitle(title ?? page?.title ?? "Explore")
        .refreshable { await load() }
        .task(id: [browseID, params]) { await load() }
    }

    /// Moods and genres: coloured tiles two across.
    private func buttons(_ shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title = shelf.title {
                Text(title).font(.title2.bold()).padding(.horizontal, 16)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach(shelf.items) { item in
                    if let button = item.button {
                        NavigationLink(value: Page.browse(button.browseID, params: button.params, title: button.title)) {
                            HStack {
                                if let color = button.color {
                                    Capsule().fill(Color(rgb: color)).frame(width: 5)
                                }
                                Text(button.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 48)
                            .background(.fill.tertiary, in: .rect(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// A chart's songs, numbered.
    private func chart(_ shelf: Shelf) -> some View {
        let tracks = shelf.items.compactMap(\.track)
        return VStack(alignment: .leading, spacing: 8) {
            if let title = shelf.title {
                Text(title).font(.title2.bold())
            }
            ForEach(Array(tracks.enumerated()), id: \.element.id) { n, track in
                HStack(spacing: 10) {
                    Text("\(n + 1)").font(.headline.monospacedDigit()).frame(width: 28)
                    TrackRow(track: track) { Playing.play(tracks, from: track, on: player, source: shelf.title) }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func load() async {
        error = nil
        do {
            page = try await ytm.browse(browseID, params: params)
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

extension Color {
    /// A colour as YouTube Music gives one: 0xAARRGGBB.
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
                  blue: Double(rgb & 0xFF) / 255)
    }
}
