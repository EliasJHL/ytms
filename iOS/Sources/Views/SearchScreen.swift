import SwiftUI
import YTMKit

/// Search: recent searches and YouTube Music's suggestions while typing, then filter chips, the top
/// result and the results. With nothing typed, Explore's moods and genres.
struct SearchScreen: View {
    @State private var text = ""
    @State private var query: String?
    @State private var queries: [String] = []
    @State private var hits: [ShelfItem] = []
    /// What a link typed or pasted plays or opens, looked up here: a List row's own task kept being restarted.
    @State private var linkTarget: Result<LinkTarget, any Error>?
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router

    var body: some View {
        Group {
            if let query {
                SearchResultsView(query: query)
                    .id(query)
            } else if !text.isEmpty || !account.searches.matching("").isEmpty {
                suggestionList
            } else {
                BrowseScreen(browseID: "FEmusic_moods_and_genres", title: "Search")
            }
        }
        .navigationTitle(query ?? "Search")
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Songs, albums, artists")
        .onSubmit(of: .search) { if YouTubeLink(text) == nil { run(text) } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // A link copied in YouTube or anywhere: pasted, it shows what it plays or opens.
                PasteButton(payloadType: String.self) { strings in
                    guard let pasted = strings.first else { return }
                    query = nil
                    text = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                .labelStyle(.iconOnly)
            }
        }
        .onChange(of: router.link, initial: true) { _, link in
            guard let link else { return }
            query = nil
            text = link
            router.link = nil
        }
        .onChange(of: text) { _, typed in
            if typed.isEmpty { query = nil }
        }
        .task(id: text) { await suggest() }
        .task(id: YouTubeLink(text)) { await lookUp(YouTubeLink(text)) }
        #if DEBUG
        .onAppear { if let q = UserDefaults.standard.string(forKey: "ytmsSearch"), query == nil { run(q) } }
        #endif
    }

    private var suggestionList: some View {
        List {
            if YouTubeLink(text) != nil {
                LinkRow(target: linkTarget)
            }
            ForEach(account.searches.matching(text), id: \.self) { recent in
                Button { run(recent) } label: {
                    Label(recent, systemImage: "clock.arrow.circlepath")
                }
                .foregroundStyle(.primary)
            }
            ForEach(queries.filter { q in !account.searches.matching(text).contains(q) }, id: \.self) { q in
                Button { run(q) } label: {
                    Label(q, systemImage: "magnifyingglass")
                }
                .foregroundStyle(.primary)
            }
            ForEach(hits) { hit in
                SuggestionHit(item: hit)
            }
        }
        .listStyle(.plain)
    }

    private func run(_ q: String) {
        let q = q.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        text = q
        account.searches.add(q)
        query = q
    }

    private func lookUp(_ link: YouTubeLink?) async {
        linkTarget = nil
        guard let link else { return }
        do {
            linkTarget = .success(try await ytm.open(link))
        } catch is CancellationError {
        } catch {
            linkTarget = .failure(error)
        }
    }

    private func suggest() async {
        guard !text.isEmpty, query != text else {
            queries = []
            hits = []
            return
        }
        try? await Task.sleep(for: .milliseconds(150))   // debounce: one ask per pause in typing
        guard !Task.isCancelled, let found = try? await ytm.searchSuggestions(text) else { return }
        queries = found.queries
        hits = found.hits
    }
}

/// A song, album or artist among the suggestions.
private struct SuggestionHit: View {
    let item: ShelfItem
    @Environment(Player.self) private var player

    var body: some View {
        if let track = item.track {
            TrackRow(track: track) { Playing.playRadio(from: track, on: player) }
        } else if let page = item.destination {
            NavigationLink(value: page) {
                HStack(spacing: 12) {
                    ArtworkView(url: item.thumbnails.url(atLeast: 120))
                        .frame(width: 48, height: 48)
                        .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 6)))
                    VStack(alignment: .leading) {
                        Text(item.title).lineLimit(1)
                        Text(item.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

/// A search's results: filter chips, the top result, then a section per kind; a filter's results load on.
struct SearchResultsView: View {
    let query: String
    @State private var filter: SearchFilter?
    @State private var results: SearchResults?
    @State private var more: [ShelfItem] = []
    @State private var continuation: String?
    @State private var error: String?
    @Environment(Player.self) private var player

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                filters
                if let top = results?.topResult {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Top result").font(.title2.bold()).padding(.horizontal, 16)
                        topResult(top).padding(.horizontal, 16)
                    }
                }
                ForEach(results?.sections ?? []) { section in
                    if section.items.allSatisfy({ $0.track != nil }) {
                        trackList(section.title, section.items.compactMap(\.track))
                    } else {
                        // "All" gives one untitled section of everything mixed: a list reads better on a phone.
                        itemList(section.title, section.items)
                    }
                }
                if !more.isEmpty {
                    if more.allSatisfy({ $0.track != nil }) {
                        trackList(nil, more.compactMap(\.track))
                    } else {
                        itemList(nil, more)
                    }
                }
                if continuation != nil {
                    ProgressView().frame(maxWidth: .infinity).task { await loadMore() }
                }
            }
            .padding(.vertical, 8)
        }
        .pageStatus {
            if let error {
                LoadFailure(title: "Search failed", error: error, retry: load)
            } else if results == nil {
                ProgressView()
            } else if results?.sections.isEmpty == true && results?.topResult == nil {
                ContentUnavailableView.search(text: query)
            }
        }
        .task(id: filter) { await load() }
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip("All", nil)
                ForEach(SearchFilter.allCases, id: \.self) { chip(LocalizedStringKey($0.rawValue.capitalized), $0) }
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }

    private func chip(_ title: LocalizedStringKey, _ value: SearchFilter?) -> some View {
        Button(title) { filter = value }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(filter == value ? .primary : .secondary)
            .fontWeight(filter == value ? .semibold : .regular)
    }

    @ViewBuilder private func topResult(_ top: ShelfItem) -> some View {
        if let track = top.track {
            TrackRow(track: track) { Playing.playRadio(from: track, on: player) }
        } else if let page = top.destination {
            NavigationLink(value: page) {
                HStack(spacing: 14) {
                    ArtworkView(url: top.thumbnails.url(atLeast: 300))
                        .frame(width: 96, height: 96)
                        .clipShape(top.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 8)))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(top.title).font(.title3.bold()).lineLimit(2)
                        Text(top.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                .padding(12)
                .background(.fill.quaternary, in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)
        }
    }

    private func trackList(_ title: String?, _ tracks: [Track]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(.title2.bold()) }
            ForEach(tracks) { track in
                TrackRow(track: track) {
                    // A list of songs plays on from the one tapped; a song alone starts its radio.
                    if filter == .songs || filter == .videos {
                        Playing.playRadio(from: track, on: player)
                    } else {
                        Playing.play(tracks, from: track, on: player, source: query)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func itemList(_ title: String?, _ items: [ShelfItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { Text(title).font(.title2.bold()) }
            ForEach(items) { item in
                SuggestionHit(item: item)
            }
        }
        .padding(.horizontal, 16)
    }

    private func load() async {
        error = nil
        results = nil
        more = []
        do {
            let found = try await ytm.search(query, filter: filter)
            results = found
            continuation = filter == nil ? nil : found.continuation
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let token = continuation else { return }
        continuation = nil
        guard let page = try? await ytm.search(continuation: token) else { return }
        more += page.sections.flatMap(\.items)
        continuation = page.continuation
    }
}

/// A YouTube or YouTube Music link typed or pasted into Search: what it plays or opens, and what can be done with it.
private struct LinkRow: View {
    let target: Result<LinkTarget, any Error>?
    @Environment(Player.self) private var player
    @Environment(Router.self) private var router

    var body: some View {
        switch target {
        case .success(let target)?:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ArtworkView(url: target.item.thumbnails.url(atLeast: 120))
                        .frame(width: 56, height: 56)
                        .clipShape(target.item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 6)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(target.item.title).font(.headline).lineLimit(2)
                        Text(target.kind).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(target.actions, id: \.self) { action in
                            Button(action.title, systemImage: action.symbol) {
                                target.perform(action, on: player) { item in
                                    if let page = item.destination { router.open(page) }
                                }
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        case .failure(let error)?:
            Label(linkFailure(error), systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary)
        case nil:
            Label("Looking up the link…", systemImage: "link")
                .foregroundStyle(.secondary)
        }
    }
}
