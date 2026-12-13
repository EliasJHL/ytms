import SwiftUI
import YTMKit

/// Settings: the accounts (switch, add, sign out), Playback, Lyrics and Content, as the Mac's panes.
struct SettingsScreen: View {
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Router.self) private var router
    @AppStorage("lyricsSource") private var lyricsSource = LyricsPreference.automatic
    @AppStorage("reportHistory") private var reportHistory = true
    @AppStorage("downloadLyrics") private var downloadLyrics = true
    @State private var copiedReport = false
    @State private var signingIn = false

    var body: some View {
        @Bindable var player = player
        Form {
            accounts
            Section("Playback") {
                Toggle("Autoplay similar songs", isOn: $player.autoplay)
                Toggle("Crossfade", isOn: $player.settings.enabled)
                if player.settings.enabled {
                    HStack {
                        Text("Length")
                        Slider(value: $player.settings.length, in: 1...12, step: 1)
                        Text("\(Int(player.settings.length)) s").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Picker("Starts", selection: $player.settings.start) {
                        Text("Where the music ends").tag(FadeStart.smart)
                        Text("Before the file ends").tag(FadeStart.fixed)
                    }
                    Picker("Curve", selection: $player.settings.curve) {
                        Text("Equal power").tag(FadeCurve.equalPower)
                        Text("Linear").tag(FadeCurve.linear)
                        Text("S-curve").tag(FadeCurve.sCurve)
                    }
                    Toggle("Quick fade when skipping", isOn: $player.settings.quickFadeOnSkip)
                    Toggle("Gapless albums", isOn: $player.settings.gaplessAlbums)
                }
                Toggle("Match loudness", isOn: $player.sound.matchesLoudness)
                Picker("Speed", selection: $player.sound.speed) {
                    ForEach([Float(0.75), 1, 1.25, 1.5, 2], id: \.self) { Text("\($0.formatted())×").tag($0) }
                }
            }
            Section("Lyrics") {
                Picker("Source", selection: $lyricsSource) {
                    Text("Automatic").tag(LyricsPreference.automatic)
                    Text("LRCLib first").tag(LyricsPreference.lrclib)
                    Text("YouTube Music only").tag(LyricsPreference.youTubeMusic)
                }
            }
            if account.isSignedIn {
                Section {
                    Toggle("Add plays to History", isOn: $reportHistory)
                    Toggle("Restricted Mode", isOn: Binding { account.restrictedMode } set: { on in
                        Task { await account.setRestrictedMode(on) }
                    })
                } header: {
                    Text("Content")
                } footer: {
                    Text("Restricted Mode hides songs and videos YouTube marks as mature.")
                }
            }
            Section {
                Toggle("Save lyrics with downloads", isOn: $downloadLyrics)
            } header: {
                Text("Downloads")
            } footer: {
                Text("Downloads are in Files › On My iPhone › ytms.")
            }
            Section {
                Button(copiedReport ? "Copied" : "Copy Diagnostic Report", systemImage: "stethoscope") {
                    Task {
                        UIPasteboard.general.string = await DiagnosticReport.make(player: player, account: account)
                        copiedReport = true
                    }
                }
            } header: {
                Text("Diagnostics")
            } footer: {
                Text("What ytms did over the last 3 days, to paste where you ask for help. It never holds your name, "
                     + "email, account IDs, sign-in tokens, searches or playlist names.")
            }
            Section("Storage") {
                LabeledContent("Downloads",
                               value: ByteCountFormatter.string(fromByteCount: downloads.index.items.reduce(0) {
                                   $0 + downloads.size(of: $1)
                               }, countStyle: .file))
            }
            Section {
                LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
                               as? String ?? "?")
            } footer: {
                Text("ytms for iPhone, after kasvith's ytms for Mac.")
            }
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $signingIn) { SignInSheet() }
    }

    @ViewBuilder private var accounts: some View {
        Section {
            ForEach(account.accounts) { saved in
                Button { Task { await account.use(Identity(account: saved.id)) } } label: {
                    HStack(spacing: 12) {
                        ArtworkView(url: saved.photo?.artwork(size: 96))
                            .frame(width: 40, height: 40)
                            .clipShape(.circle)
                        VStack(alignment: .leading) {
                            Text(saved.displayName).foregroundStyle(.primary)
                            if let premium = saved.isPremium {
                                Text(premium ? "Premium" : "Free").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if account.identity == Identity(account: saved.id) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .swipeActions {
                    Button("Sign Out", role: .destructive) { Task { await account.signOut(saved.id) } }
                }
                // Its brand channels: the same Google account, going as one of the channels it manages.
                ForEach(saved.channels, id: \.pageID) { channel in
                    Button {
                        Task { await account.use(Identity(account: saved.id, pageID: channel.pageID)) }
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkView(url: channel.photo?.artwork(size: 96))
                                .frame(width: 30, height: 30)
                                .clipShape(.circle)
                            VStack(alignment: .leading) {
                                Text(channel.name).foregroundStyle(.primary)
                                if let handle = channel.handle {
                                    Text(handle).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if account.identity == Identity(account: saved.id, pageID: channel.pageID) {
                                Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                            }
                        }
                        .padding(.leading, 28)
                    }
                }
            }
            Button(account.accounts.isEmpty ? "Sign In to YouTube Music" : "Add Another Account",
                   systemImage: "person.crop.circle.badge.plus") { signingIn = true }
            if account.isSignedIn {
                Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    Task { await account.signOut() }
                }
            }
        } header: {
            Text("Accounts")
        } footer: {
            Text("Each account's session stays in this iPhone's Keychain. Swipe an account to sign it out.")
        }
    }
}

/// Google sign-in in a sheet: the Mac's SignInView, whose web view hands back music.youtube.com's cookies.
struct SignInSheet: View {
    @Environment(Account.self) private var account

    var body: some View {
        NavigationStack {
            SignInView { cookies in
                Task { await account.signIn(cookies: cookies) }
            }
            .navigationTitle("Sign In")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Save to Playlist: the account's own playlists, a check on those that hold the songs; a tap adds or takes out.
struct SaveToPlaylistSheet: View {
    let songs: [QueueItem]
    @State private var naming = false
    @State private var newTitle = ""
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Button("New Playlist…", systemImage: "plus") { naming = true }
                ForEach(account.playlists.filter(\.isEditable), id: \.browseID) { playlist in
                    Button { Task { await account.saver.toggle(songs, in: playlist) } } label: {
                        HStack(spacing: 12) {
                            ArtworkView(url: playlist.thumbnails.url(atLeast: 120))
                                .frame(width: 44, height: 44)
                                .clipShape(.rect(cornerRadius: 6))
                            VStack(alignment: .leading) {
                                Text(playlist.title).foregroundStyle(.primary).lineLimit(1)
                                if let count = account.saver.songCount(of: playlist) {
                                    Text(count == 1 ? "1 song" : "\(count) songs")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if account.saver.holds(songs, playlist) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }
            }
            .navigationTitle(songs.count == 1 ? "Save to Playlist" : "Save \(songs.count) Songs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task {
                if account.playlists.isEmpty { try? await account.loadPlaylists() }
                await account.saver.loadHoldings(of: songs)
            }
            .alert("New Playlist", isPresented: $naming) {
                TextField("Title", text: $newTitle)
                Button("Cancel", role: .cancel) { newTitle = "" }
                Button("Create") {
                    let title = newTitle
                    newTitle = ""
                    Task {
                        if await account.saver.create(title: title, privacy: .private, with: songs) != nil { dismiss() }
                    }
                }
            } message: {
                Text("A private playlist with \(songs.count == 1 ? "this song" : "these songs") in it.")
            }
        }
        .presentationDetents([.medium, .large])
    }
}
