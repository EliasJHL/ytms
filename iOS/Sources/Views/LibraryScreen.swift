import SwiftUI
import YTMKit

/// Library: Liked Songs, Downloads, Albums, Artists and History, then the account's playlists.
struct LibraryScreen: View {
    @State private var error: String?
    @State private var naming = false
    @State private var newTitle = ""
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads

    var body: some View {
        List {
            Section {
                row("Liked Songs", "heart.fill", .pink, .liked)
                row("Downloads", "arrow.down.circle.fill", .green, .downloads)
                row("Albums", "square.stack.fill", .orange, .library(.albums))
                row("Artists", "music.microphone", .purple, .library(.artists))
                row("History", "clock.fill", .blue, .history)
            }
            if account.isSignedIn {
                Section {
                    ForEach(account.playlists, id: \.browseID) { playlist in
                        NavigationLink(value: playlist.browseID == "VLLM" ? Page.liked : .collection(playlist.browseID)) {
                            HStack(spacing: 12) {
                                ArtworkView(url: playlist.thumbnails.url(atLeast: 120))
                                    .frame(width: 52, height: 52)
                                    .clipShape(.rect(cornerRadius: 6))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(playlist.title).lineLimit(1)
                                    Text(playlist.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Playlists")
                        Spacer()
                        Button("New Playlist", systemImage: "plus") { naming = true }
                            .labelStyle(.iconOnly)
                    }
                }
            }
        }
        .pageStatus {
            if account.isSignedIn, account.playlists.isEmpty, let error {
                LoadFailure(title: "Couldn't load your playlists", error: error, retry: load)
            }
        }
        .navigationTitle("Library")
        .toolbar { AccountToolbarItem() }
        .refreshable { await load() }
        .task(id: account.identity) { await load() }
        .alert("New Playlist", isPresented: $naming) {
            TextField("Title", text: $newTitle)
            Button("Cancel", role: .cancel) { newTitle = "" }
            Button("Create") {
                let title = newTitle
                newTitle = ""
                Task { _ = await account.createPlaylist(title: title, description: "", privacy: .private) }
            }
            .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
        } message: {
            Text("A private playlist on your YouTube Music account.")
        }
    }

    private func row(_ title: LocalizedStringKey, _ icon: String, _ color: Color, _ page: Page) -> some View {
        NavigationLink(value: page) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon).foregroundStyle(color)
            }
        }
    }

    private func load() async {
        guard account.isSignedIn else { return }
        do {
            try await account.loadPlaylists()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Library › Albums or Artists, in the order picked (remembered, as on the Mac).
struct LibrarySectionScreen: View {
    let section: LibrarySection
    @State private var page: LibraryPage?
    @State private var items: [ShelfItem] = []
    @State private var requested: LibrarySort?
    @State private var error: String?
    @Environment(Account.self) private var account

    var body: some View {
        List(items) { item in
            if let destination = item.destination {
                NavigationLink(value: destination) {
                    HStack(spacing: 12) {
                        ArtworkView(url: item.thumbnails.url(atLeast: 120))
                            .frame(width: 56, height: 56)
                            .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 6)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).lineLimit(1)
                            Text(item.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .pageStatus {
            if !account.isSignedIn {
                ContentUnavailableView("Sign in to see your library", systemImage: "person.crop.circle",
                                       description: Text("Settings › Sign In"))
            } else if let error {
                LoadFailure(title: "Couldn't load your library", error: error, retry: load)
            } else if page == nil {
                ProgressView()
            } else if items.isEmpty {
                ContentUnavailableView("Nothing here yet", systemImage: "music.note.list")
            }
        }
        .navigationTitle(section == .albums ? "Albums" : "Artists")
        .toolbar {
            if let sorts = page?.sorts, !sorts.isEmpty {
                Menu("Sort", systemImage: "arrow.up.arrow.down") {
                    Picker("Sort", selection: Binding { requested ?? page?.sort } set: { pick($0) }) {
                        ForEach(sorts, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                }
            }
        }
        .refreshable { await load() }
        .task(id: requested) { await load() }
    }

    private var pickedKey: String { "librarySort.\(section.rawValue)" }

    private func pick(_ sort: LibrarySort?) {
        guard let sort, sort != (requested ?? page?.sort) else { return }
        UserDefaults.standard.set(sort.title, forKey: pickedKey)
        requested = sort
    }

    private func load() async {
        guard account.isSignedIn else { return }
        let first: LibraryPage
        do {
            first = try await ytm.library(section, sort: requested)
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error.localizedDescription
            return
        }
        error = nil
        let picked = UserDefaults.standard.string(forKey: pickedKey)
        if requested == nil, let wanted = first.sorts.first(where: { $0.title == picked }), wanted != first.sort {
            requested = wanted   // reloads in the order picked last time
            return
        }
        page = first
        items = first.items
        var token = first.continuation
        for _ in 0..<50 {
            guard let next = token, let more = try? await ytm.library(continuation: next), !Task.isCancelled
            else { break }
            items += more.items
            token = more.continuation
        }
    }
}

/// History: what the account played, grouped by day; a swipe takes a song out of it.
struct HistoryScreen: View {
    @State private var sections: [HistorySection]?
    @State private var error: String?
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account

    var body: some View {
        List {
            ForEach(sections ?? []) { section in
                Section(section.title) {
                    ForEach(section.items) { item in
                        TrackRow(track: item.track) { Playing.playRadio(from: item.track, on: player) }
                            .swipeActions {
                                if let token = item.feedbackToken {
                                    Button("Remove", systemImage: "trash", role: .destructive) {
                                        remove(item.id, token: token)
                                    }
                                }
                            }
                    }
                }
            }
        }
        .listStyle(.plain)
        .pageStatus {
            if !account.isSignedIn {
                ContentUnavailableView("Sign in to see your history", systemImage: "clock",
                                       description: Text("Settings › Sign In"))
            } else if let error, sections == nil {
                LoadFailure(title: "Couldn't load your history", error: error, retry: load)
            } else if sections == nil {
                ProgressView()
            } else if sections?.isEmpty == true {
                ContentUnavailableView("Nothing played yet", systemImage: "clock")
            }
        }
        .navigationTitle("History")
        .refreshable { await load() }
        .task(id: account.identity) { await load() }
    }

    private func remove(_ id: String, token: String) {
        guard var all = sections else { return }
        for n in all.indices { all[n].items.removeAll { $0.id == id } }
        sections = all.filter { !$0.items.isEmpty }
        Task {
            do {
                try await ytm.removeFromHistory(token)
            } catch {
                account.fail("Couldn't remove it from History", error)
                await load()
            }
        }
    }

    private func load() async {
        guard account.isSignedIn else { return }
        do {
            sections = try await ytm.history()
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Downloads: each song, album or playlist kept on this iPhone, to play offline.
struct DownloadsScreen: View {
    @State private var confirmingRemoveAll = false
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player

    var body: some View {
        List {
            ForEach(downloads.index.items) { item in
                Button { play(item) } label: {
                    HStack(spacing: 12) {
                        ArtworkView(url: item.artworkURL)
                            .frame(width: 52, height: 52)
                            .clipShape(.rect(cornerRadius: 6))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).lineLimit(1)
                            Text(item.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if let progress = downloads.progress(of: item) {
                            ProgressView(value: progress)
                                .progressViewStyle(.circular)
                                .frame(width: 24)
                        } else {
                            Text(ByteCountFormatter.string(fromByteCount: downloads.size(of: item), countStyle: .file))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .foregroundStyle(.primary)
                .swipeActions {
                    Button("Remove", systemImage: "trash", role: .destructive) { downloads.remove(item) }
                }
            }
        }
        .listStyle(.plain)
        .pageStatus {
            if downloads.index.items.isEmpty {
                ContentUnavailableView("No downloads yet", systemImage: "arrow.down.circle",
                                       description: Text("Download a song, an album or a playlist from its menu."))
            }
        }
        .navigationTitle("Downloads")
        .toolbar {
            if !downloads.index.items.isEmpty {
                Button("Remove All", role: .destructive) { confirmingRemoveAll = true }
            }
        }
        .confirmationDialog("Remove all downloads?", isPresented: $confirmingRemoveAll, titleVisibility: .visible) {
            Button("Remove All", role: .destructive) { downloads.removeAll() }
        } message: {
            Text("They're deleted from this iPhone. You can download them again.")
        }
    }

    private func play(_ item: DownloadItem) {
        let songs = downloads.queueItems(item)
        guard !songs.isEmpty else { return }
        player.play(songs, from: item.title, recording: item.card)
    }
}
