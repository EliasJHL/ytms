# ytms — native YouTube Music for macOS, in Swift

Goal: a fast, good-looking, native client with feature parity with music.youtube.com.
Reference: `../ytm-rs` (Rust/egui, ~70k lines of its own code). It shows which YouTube
endpoints and workarounds still work as of Nov 2026. We use it to learn the protocol only.

> **License:** ytm-rs is GPL-3.0. If we translate its code line by line, ytms becomes GPL too.
> Facts about the protocol (endpoints, headers, client names, itags) are fine to reuse.
> Write the Swift code from scratch.

## Decisions

| | Choice | Why |
|---|---|---|
| Platform | **macOS only**, 26+, Apple silicon and Intel, one app for each (decided; Intel added 2026-12-13) | Liquid Glass and current SwiftUI APIs. No iOS target. |
| Account | **Premium** (decided) | The signed-in stream path (step 3 below) plays what the anonymous clients refuse. |
| Listen together | **Not planned** (decided) | |
| Language | Swift 6, strict concurrency | Toolchain installed: Swift 6.4, Xcode 27.2 |
| UI | SwiftUI (AppKit only where SwiftUI can't do it: window chrome, panels) | |
| Dependencies | **None.** System frameworks only | "Pure Swift." See the list below. |
| One non-Swift asset | yt-dlp's EJS solver JS (Unlicense), run in **JavaScriptCore** | YouTube's stream challenges change with each player version, so we have to run its own JS. ytm-rs needs QuickJS for this; macOS already ships JavaScriptCore. |
| Distribution | GitHub Releases + `install.sh`, ad-hoc signed (like tic). Developer ID + notarization later. Not the App Store. | An unofficial client won't pass App Review. |

System frameworks that replace ytm-rs subsystems:

| ytm-rs (Rust, hand-built) | ytms (native) |
|---|---|
| egui + wgpu + vendored winit/epaint | SwiftUI + Metal shaders (`.layerEffect`) |
| rodio/Symphonia, hls.rs, m4a.rs | AVFoundation. AVPlayer plays HLS and AAC natively. |
| airplay.rs + airplay/ (~2.1k lines) | `AVRoutePickerView` |
| video.rs (H.264 decoded on the CPU) | `AVPlayerView` (hardware decode) |
| recognize/ (SongRec port) | ShazamKit (+ Core Audio process tap for audio from other apps) |
| media.rs / souvlaki | `MPNowPlayingInfoCenter`, `MPRemoteCommandCenter` |
| vault.rs / keyring | Keychain (`Security`) |
| tray.rs, autostart.rs, notify.rs | `MenuBarExtra`, `SMAppService`, `UserNotifications` |
| i18n (Fluent) | String Catalogs |
| QuickJS (rquickjs) | JavaScriptCore |
| login.rs (wry child process) | `WKWebView` sheet in the app process |
| sha1/hmac crates | CryptoKit (`Insecure.SHA1`) |

## Architecture

```
ytms/                       a SwiftPM package, no .xcodeproj (same setup as tic)
  Package.swift             targets: YTMKit (library), ytms (executable), YTMKitTests
  Sources/ytms/             the app: SwiftUI views, windows, menus
  Sources/YTMKit/           no UI; `swift test` runs without the app
    JSON.swift              dynamic JSON value + path subscripts (InnerTube changes too often for Codable)
    InnerTube.swift         WEB_REMIX transport: context, headers, visitor data, locale, restricted mode
    Session.swift           cookies, SAPISIDHASH, cookie rotation, brand channels, Keychain
    Models.swift            Track, Card, Shelf, Collection, ArtistPage, …
    Pages.swift             renderers → models (home, search, album, artist, playlist, library…)
    Actions.swift           like, playlist edits, subscribe, history reporting, uploads
    Streams.swift           stream resolution chain (below)
    Challenge.swift         base.js download + EJS solver in JavaScriptCore
    Lyrics.swift            sources + LRC/TTML parsing
  Sources/WidgetShared/     what the app and its widgets share: the widget snapshot, the buttons' App Intents
  Sources/ytmsWidgets/      the desktop widgets (WidgetKit), wrapped as Contents/PlugIns/ytmsWidgets.appex
  Tests/YTMKitTests/        parsers tested against recorded real responses (Fixtures/)
  Packaging/, scripts/package.sh   Info.plists and entitlements; assemble and sign dist/ytms.app
  site/                     ytms.kasvith.me: Astro + pnpm, Cloudflare Workers, install.sh
```

> No Xcode project for extensions either: the widget extension is a SwiftPM executable linked with
> `-e _NSExtensionMain` (as Xcode links an `.appex`), and package.sh runs Xcode's
> `appintentsmetadataprocessor` itself to make the `Metadata.appintents` App Intents need.

**Releases** work like tic's: push a `v*` tag → `.github/workflows/release.yml` builds `ytms.app`, writes
git-cliff notes, publishes a GitHub Release (versioned DMG + a stable `ytms.zip` and `ytms.zip.sha256`),
commits `CHANGELOG.md`, and pings the site's Cloudflare deploy hook. Install/update:
`curl -fsSL https://ytms.kasvith.me/install.sh | sh` (curl adds no quarantine flag, so the unsigned app opens).

State: one `@Observable` `Player` (queue, current item, playback state) and one `@Observable`
`Library` (cached account data), injected through the environment. Pages load with
`async` calls into YTMKit. No view-model per screen unless a screen needs one.

### InnerTube transport (from `ytmapi.rs`, `webmusic.rs`)
- `POST https://music.youtube.com/youtubei/v1/{browse|search|next|player|…}?prettyPrint=false`
- context `client`: `WEB_REMIX` and its version. Read the version and `VISITOR_DATA` from
  the `ytcfg` in music.youtube.com's HTML, cache for 24 h, fall back to a hard-coded value.
  Also send `hl`, `gl`, `timeZone`, `utcOffsetMinutes`.
- Headers: `X-YouTube-Client-Name: 67`, `X-YouTube-Client-Version`, `X-Goog-Visitor-Id`,
  `Origin`/`X-Origin`/`Referer: https://music.youtube.com`, and a Safari UA.
- Anonymous: send the cookie `SOCS=CAISAiAD` (accepts cookie consent).
- Signed in: `Cookie`, `Authorization: SAPISIDHASH {ts}_{sha1("{ts} {SAPISID} {origin}")}`
  (also the `SAPISID1PHASH`/`SAPISID3PHASH` variants), `X-Goog-AuthUser`, and
  `X-Goog-PageId` for brand channels.
- **Cookie rotation is mandatory.** Merge every `Set-Cookie` back into the session.
  `POST accounts.youtube.com/RotateCookies` every ~10 min. If a copy never picks up
  the new cookies, Google treats it as stolen and signs it out.

### Stream resolution (the risky part; from `innertube.rs`, `webmusic.rs`, `jsc.rs`)
Try in order:
1. **visionOS client** (`clientName VISIONOS`, id 101) on `www.youtube.com/youtubei/v1/player`:
   plain URLs, with no cipher and no PO token. Take itag 140 (AAC 128). AVPlayer plays it directly.
   If a network gets the "cut off at 1 MiB" experiment, play `hlsManifestUrl` instead.
   **AVPlayer plays HLS natively**, so we skip ytm-rs's whole hls.rs/ADTS path.
2. **IOS_PRODUCER** (id 92) for Made for Kids songs, which visionOS refuses.
3. **Signed-in Premium:** a `WEB_REMIX` `/player` call with `signatureTimestamp`, then solve the `n`
   and `sig` challenges. Fetch `iframe_api`, read the player id, then fetch `base.js`. Preprocess it
   once per player version with EJS in JavaScriptCore and cache it on disk. Take itag 140. Only for
   what 1–2 refuse (Premium-only, age-restricted, region-blocked): it has no PO token, which a real
   browser always sends, so the account streams as little as it can. No itag 141 (Premium's AAC 256):
   it would put every song on this path. Steps 1–2 send an anonymous visitor ID, never the account's,
   and History's stats URLs come from a signed-in `/player` asked as the song starts (as ytm-rs).
4. RSS podcast episodes: the feed's own file (`isExternallyHostedPodcast`).
5. **Not supported:** age-restricted songs without Premium. ytm-rs falls back to yt-dlp and Node,
   which is not pure Swift. We show a clear message instead.

To play, steps 1–2 take Opus (itag 251, ~130 kbps) where the song has it: the same bitrate as 140, but
better sounding. AVFoundation won't open WebM but plays Opus in fragmented MP4, so `OpusRemux` reads the
file's header and Cues (its first few hundred bytes) and remuxes each cluster to a `moof`+`mdat` as it's
asked for, the packets untouched; `OpusServer` serves that HLS on 127.0.0.1, as AVFoundation takes
playlists but not segments from a resource loader (-12881). Downloads stay itag 140, as .m4a. 774 needs
Premium's signed-in path, so it isn't taken.
Track YouTube changes through yt-dlp's `yt_dlp/extractor/youtube/_base.py` client list.

### Playback engine
`AVPlayer` with an `AVAssetResourceLoaderDelegate` on a custom URL scheme. Our URLSession
makes the range requests. This gives us:
- headers and chunked range fetches under our control
- **two `AVPlayer`s from day one**: one plays the current song, the other has the next one preloaded.
  That gives instant skips, crossfade (spec below), and gapless playback (start the next player at
  the current one's end with `setRate(_:time:atHostTime:)`)
- a disk cache, which downloads and offline play reuse
- AirPlay, Now Playing and background audio, all free

For DSP we attach an `MTAudioProcessingTap` to each item's audio mix: a 10-band EQ (`vDSP.Biquad`),
an FFT for the visualizer, and silence detection for "skip silence". Loudness normalization uses
the player response's `loudnessDb`, set as the volume. Speed uses `rate` with `.spectral` pitch.
> ponytail: taps don't run on the HLS fallback, and pitch can't change without changing speed. If
> those matter, swap in an AVAudioEngine pipeline (own demux → AVAudioConverter → EQ/TimePitch
> nodes) behind the same `Player` interface.

## Design & UX

Design canvas: https://claude.ai/artifact/8UnK4gdMD6WytwBmmqdTpG. It has 5 screens, and the
crossfade screen is interactive.

**Principles**
- It should look like it came with the Mac. Use SwiftUI's own components: sidebar `List`, `Table`,
  `Form(.grouped)`, toolbar, `Settings` scene, `.inspector`, `MenuBarExtra`. Use SF Symbols,
  the system font and semantic colors.
- **Liquid Glass from the system, never imitated.** The sidebar and toolbar get it for free. Our own floating
  controls use `.glassEffect(.regular.interactive())`: the player capsule or bar, the Now Playing tabs, and
  the mini player. Controls that sit together share a `GlassEffectContainer`, so they merge and split as
  they move. Content runs under the sidebar with `.backgroundExtensionEffect()`, so album colors show through the glass.
- **Motion:** springs everywhere. The artwork flies from the player into Now Playing (`matchedGeometryEffect`),
  and the player glass morphs into the Now Playing controls (`glassEffectID`). The inspector slides in.
  The artwork shrinks a little when paused. The playing row's bars bounce.
- **Only one custom-drawn surface: Now Playing** (living artwork + lyrics). Everything else stays
  plain, so that one stands out.
- **Defaults come from the system**: light/dark follows the Mac (Automatic), the accent follows the Mac
  (with Multicolor, ytms red), and Reduce Transparency turns Liquid Glass off. Each can be overridden in
  Settings › Appearance.
- **Liquid Glass can be turned off** (Settings › Appearance › Liquid Glass). Off swaps every `.glassEffect`
  for a solid window-background fill. Reduce Transparency forces it off.
- **Settings is a real `Settings` scene**: its own non-modal window with traffic lights (zoom disabled), the
  pane name as its title, and icon tabs in the toolbar (General, Appearance, Playback, Sound, Lyrics,
  Downloads, Account). Each pane is a `Form(.grouped)` built only from stock controls: `Toggle` (switch, in
  the accent color), `Picker` (pop-up menu or segmented), `Slider`, the accent-color dots, and push buttons.
  It has no custom styling.
- Respect Reduce Motion, Reduce Transparency and Increase Contrast. Pause the shader and the visualizer
  while the window is hidden, to save battery.

**Window**
- Sidebar: Search · Home · Explore · *Library* (Liked, Songs, Albums, Artists, Podcasts, History,
  Uploads, Downloads) · *Playlists* (yours; you can drop songs onto them).
- Content: a `NavigationStack` per sidebar item, with back/forward (⌘[ ⌘]).
- Player style, chosen in Settings › Appearance › Style (preview tiles, like System Settings › Appearance):
  **A** a capsule in the toolbar (the Music.app pattern, *the default*); **B** a glass bar floating at the
  bottom (the YTM/Spotify pattern); **C** a player card docked at the bottom of the sidebar.
- Inspector on the right for Up Next or Lyrics (⌥⌘U / ⌥⌘L), so you can read lyrics without leaving the page.
- Now Playing fills the window (click the artwork, or ⌘⇧N), with tabs Lyrics · Up Next · Related · Credits.

**Living in macOS**

| Surface | API |
|---|---|
| Media keys, Control Center, AirPods, Lock Screen | `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` |
| AirPlay | `AVRoutePickerView` |
| Menu bar extra (now playing, Up Next, crossfade, sleep timer) | `MenuBarExtra(.window)` |
| Mini player, square or strip, floats on top, ⌥⌘M | `NSPanel` |
| Dock menu (Pause, Next, Like, Start radio, Crossfade) | `applicationDockMenu` |
| Menus and shortcuts: Space, ⌘→/⌘←, ⌘↑/⌘↓, ⌘L (go to current), ⌘R (repeat), ⌘F | SwiftUI `Commands` |
| Global hotkeys | `RegisterEventHotKey` |
| Song-change banner, only when ytms is in the background | `UserNotifications` |
| Shortcuts, Siri and Spotlight actions (Play playlist…, Like current song, Start radio) | App Intents |
| Library items in Spotlight search | CoreSpotlight |
| Desktop widgets (Now Playing, Recently Played) | WidgetKit |
| Share, Handoff to YTM on iPhone | `ShareLink`, `NSUserActivity.webpageURL` |
| Drag songs out as links, drop links to play, drop audio files to upload | `Transferable` |
| Open at login, Keychain | `SMAppService`, `Security` |

**Crossfade** (YTM has none, so this is ytms's signature feature)
- Settings › Playback: on/off; length 1–12 s; *Start the fade*: **Fixed** (the last N seconds of
  the file) or **Smart** (the last N seconds of the *music*); *Curve*: Equal power (default) / Linear / S-curve.
- Exceptions: albums played in order stay gapless. Skipping by hand does a quick 0.8 s fade. Normalize
  both songs' loudness first, so the fade has no volume jump.
- Smart: once the current song's file is fully cached, `AVAssetReader` decodes its last 30 s and finds
  the last 50 ms window above −50 dBFS. That point is where the music ends, and the fade ends there.
  The next song's leading silence is trimmed the same way.
- Mechanics: at the fade start, the preloaded player starts at volume 0. Each player gets the curve as
  ~16 linear segments of `AVMutableAudioMixInputParameters.setVolumeRamp`: accurate to the sample, with no
  timer. Then the two players swap roles. The next song's stream is resolved 30 s before the fade starts.
- During a fade: the toolbar player shows "A → B". Now Playing info switches at the midpoint. Song A's
  history and scrobble count up to the end of the fade. The queue shows "⤫ 6 s" or "gapless" between songs.
  The menu bar extra and the Dock menu have a quick on/off.

## Milestones

Each milestone ends with a usable app, not a partly built layer.

**M0 — Spike: prove the three risks (≈1 week, YTMKit + a throwaway window)**
- [x] Anonymous: home feed + search parsed into models; play a song through the visionOS URL in AVPlayer
- [x] HLS fallback plays
- [x] Sign in through `WKWebView` → collect the cookies from the `music.youtube.com` landing →
      SAPISIDHASH request returns the library. Rotation keeps the session alive for 24 h or more.
- [x] Premium: base.js + EJS in JavaScriptCore solve `n`/`sig`; itag 141 plays past the first 1 MiB
- [x] Record fixtures of real responses for parser tests

**M1 — Core listening app**
- [x] App shell: `NavigationSplitView` sidebar (Home, Explore, Library, playlists), toolbar search with suggestions
- [x] Pages: Home (shelves, mood chips, continuation), Explore (new releases, charts, moods & genres),
      Search (filters: songs, videos, albums, artists, playlists, podcasts; "more" continuation),
      Album, Artist (+ releases), Playlist (with continuations)
- [x] Player bar: art, title/artist links, transport, seek, volume, like, queue toggle
- [x] Queue: play next, add to queue, drag to reorder, radio/autoplay (`next` with `RDAMVM…`),
      shuffle, repeat
- [ ] Two-player engine: prefetch, gapless, **crossfade (Fixed + Smart, curves, exceptions)**
- [x] Media keys + Now Playing info, AirPlay picker, menu bar commands, artwork cache (`URLCache` + downsampling)

**M2 — Account parity**
- [ ] Sign-in/out, account switcher, brand channels, Premium detection
- [ ] Library tabs: playlists, saved songs, liked, albums, artists, podcasts, history, uploads
- [ ] Like/dislike, save to library, subscribe, save album/playlist
- [ ] Playlist CRUD: create, edit (title, description, privacy, cover), add/remove/reorder, delete, collaboration
- [x] **Watch-history reporting** (`report_play` / watchtime pings), so YTM's history and
      recommendations stay in sync. Easy to forget, and it's what makes the client feel like YTM.
- [ ] Explicit filter + Restricted Mode, language/country of results

**M3 — Now Playing (where the app looks good or doesn't)**
- [ ] Full-window Now Playing: large art, animated backdrop (blurred art + a Metal distortion
      shader driven by `TimelineView` and the visualizer's level)
- [ ] Synced lyrics, word-by-word karaoke from TTML, plain fallback. Sources: YTM's own lyrics tab,
      LRCLib, Unison. Per-song offset, translation/romanization when the source has it.
- [x] Up next / Related / Comments tabs; credits on the cover's back (it flips). Comments: Top or Newest,
      replies in place, like/dislike, comment and reply; a page at a time, shimmering while it loads
- [ ] Music video mode (AVPlayerView on the video HLS), song ↔ video pairing
- [x] Mini player (`NSPanel`, floating) + `MenuBarExtra` controls

**M4 — Sound & playback extras**
- [ ] EQ with presets, normalization, speed, sleep timer, A-B repeat
- [ ] Skip silence, SponsorBlock (`sponsor.ajay.app`) for music videos
- [ ] Visualizer

**M5 — Desktop polish**
- [x] Downloads: m4a passthrough export with metadata (title, artist, album, art, lyrics) and
      kept-downloaded playlists, Library › Downloads, offline play
- [ ] Uploads (resumable `upload.youtube.com` protocol, drag files onto the window)
- [ ] Settings scene, global hotkeys (Carbon `RegisterEventHotKey`), notifications, open at login,
      Dock menu, proxy setting, deep links (`ytms://`, music.youtube.com URLs)
- [ ] App Intents (Shortcuts/Siri), CoreSpotlight, WidgetKit widgets, Share/Handoff, drag & drop
- [ ] Appearance settings: Style A/B/C (default A), Automatic/Light/Dark, accent (default: System), Liquid Glass
- [ ] Accessibility pass (VoiceOver labels, keyboard navigation), String Catalog localization

**M6 — Integrations**
- [ ] Last.fm (needs our own API key), ListenBrainz, Discord Rich Presence (Unix-socket IPC)
- [ ] Recognize song: ShazamKit + process tap
- [ ] Transfer from Spotify (WKWebView `sp_dc` sign-in, match, review, create playlist)
- [ ] Podcasts (shows, episodes, RSS episodes)

## Deferred / out of scope
- Listen together (decided: not planned), iOS (decided: macOS only).
- Chromecast (no Cast SDK on macOS), Windows/Linux, the yt-dlp fallback,
  Apple Music animated covers, the Stream Deck WebSocket, auto-update (Sparkle is a dependency;
  a GitHub-release check or Homebrew cask is enough to start).
- Better Lyrics' API: it needs Cloudflare Turnstile, and ytm-rs uses its maintainer's private
  proxy (`ytm-rs-lyrics.grapedjuice.workers.dev`), which we shouldn't call.

## Risks
1. **YouTube anti-bot churn.** The visionOS-client trick can stop working any week. Mitigations:
   keep several client profiles in one table, fall back to HLS, keep the Premium web path, and follow yt-dlp.
   The last resort is a BotGuard PO token minted in a hidden `WKWebView`. That's big; build it only if forced.
2. **Account safety.** An unofficial client and wrong cookie handling can get sessions revoked.
   Rotation and Set-Cookie merging must be correct from M0.
3. **Parser breakage.** Renderers change shape. Parsers return partial results rather than
   failing a whole page. Fixture tests catch regressions; refresh fixtures when YouTube changes.

## Open questions
1. Crossfade defaults: on or off for new installs, and Smart or Fixed?
2. A manual DJ-style crossfader slider as well, or only automatic crossfades?
