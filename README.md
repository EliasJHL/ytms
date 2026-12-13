<div align="center">
  <img src="Assets/AppIcon/ytms-icon-1024.png" width="128" alt="ytms icon">
  <h1>ytms</h1>
  <p><strong>A native YouTube Music app for macOS, in pure Swift.</strong></p>

[![CI](https://github.com/kasvith/ytms/actions/workflows/ci.yml/badge.svg)](https://github.com/kasvith/ytms/actions/workflows/ci.yml)
[![GitHub Release](https://img.shields.io/github/v/release/kasvith/ytms)](https://github.com/kasvith/ytms/releases/latest)
[![GitHub Downloads](https://img.shields.io/github/downloads/kasvith/ytms/total)](https://github.com/kasvith/ytms/releases)
[![License: MIT](https://img.shields.io/github/license/kasvith/ytms)](LICENSE)

<a href="https://buymeacoffee.com/kasvith"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" height="40" alt="Buy me a coffee"></a>

<a href="https://ytms.kasvith.me"><img src="site/public/og.png" alt="A real Mac app for YouTube Music: the ytms window with a glass sidebar and a Home page of albums, its mini player, and Crossfade, Gapless, Synced lyrics and Offline"></a>

</div>

ytms plays YouTube Music in a real Mac app, in pure Swift: SwiftUI and Apple's own frameworks, no
Electron and no web view for the interface.

> [!IMPORTANT]
> ytms is not affiliated with, endorsed by, or connected to YouTube or Google in any way. Use it at your
> own discretion.

## Features

- **Crossfade** between songs, 1 to 12 seconds, with Equal power, Linear or S-curve fades and matched
  loudness. **Gapless** albums, and a quick 0.8 s fade when you skip.
- **Now Playing** with the album's colours moving behind it, **synced lyrics** (LRCLib or YouTube
  Music) and related songs.
- **Your library**: Home, Explore, search, radio and Autoplay; playlists, albums, artists, Liked songs
  and History. Make and edit playlists; what you play goes into your YouTube Music history.
- **Picks up where you left off**: ytms reopens on the song and queue you were playing, paused at the
  same moment, and Home starts with **Recently played**, kept for each account.
- **Search as you type** (**⌘F**): your recent searches, YouTube Music's suggestions and the top
  artists, albums and songs, right under the search field.
- **Offline downloads** of songs, albums and playlists.
- **Liquid Glass**, with a switch to turn it off, and three player styles: toolbar, floating bar or
  sidebar card.
- **A mini player you can keep** (**⌥⌘M**): the album cover, the cover with Up Next or the lyrics,
  or a strip, above your other windows and on every Space.
- **Full screen** with no band across the top, and a Now Playing whose controls fade when the pointer
  rests.
- **At home in macOS**: media keys and Control Center, AirPlay, a menu bar player, a Dock menu,
  notifications, a sleep timer and Discord status.
- **Opus audio**: songs stream anonymously as Opus at about 130 kbps where YouTube has it, otherwise as
  AAC at 128 kbps, with or without Premium. Sign in with Google for your library, History and
  Premium-only songs; the session stays in your Keychain.
- **Updates itself** from GitHub Releases.

## Requirements

macOS **15** or later, on Apple silicon or Intel (each has its own download). Liquid Glass needs macOS 26;
on macOS 15 the glass is a frosted material.

## Install

Paste this in Terminal:

```sh
curl -fsSL https://ytms.kasvith.me/install.sh | sh
```

It installs ytms to `/Applications` (or `~/Applications` on a non-admin account), checks the download
against its SHA-256, and opens it. Run it again any time to update, though ytms also updates itself.
ytms isn't notarized, and macOS adds a quarantine flag to apps downloaded in a browser, which makes
Gatekeeper block the first launch; `curl` doesn't add that flag, so this just works. The script is
short and readable: [`site/public/install.sh`](site/public/install.sh).

**Or download it by hand:** get the `.dmg` for your Mac (`apple-silicon` or `intel`) from the
[latest release](https://github.com/kasvith/ytms/releases/latest), move **`ytms.app`** to
`/Applications`, then clear the quarantine flag once:

```sh
xattr -c /Applications/ytms.app
```

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| **Space** | Play or pause (outside text fields) |
| **⌘→** / **⌘←** | Next / previous song |
| **⌘F** | Search |
| **⌘[** / **⌘]** | Back / forward |
| **⇧⌘N** | Now Playing |
| **⌥⌘M** | Mini player |
| **⌃⌘F** | Full screen |
| **⌘0** | Bring back the main window |

## Build from source

ytms is a Swift package, no `.xcodeproj` needed. It builds with Xcode 26 or later (Swift 6.2).

```sh
swift build && swift test
swift run ytms                 # launch unbundled (dev)
./scripts/package.sh --open    # assemble and open dist/ytms.app
```

See [`AGENTS.md`](AGENTS.md) for the layout and [`PLAN.md`](PLAN.md) for the design and roadmap.

## Development & releases

- **CI** (`.github/workflows/ci.yml`) builds, tests and lints every push and pull request.
- **Changelog** is generated from [Conventional Commits](https://www.conventionalcommits.org) with
  [git-cliff](https://git-cliff.org) and kept in [`CHANGELOG.md`](CHANGELOG.md); the website shows it at
  [ytms.kasvith.me/changelog](https://ytms.kasvith.me/changelog/).
- **Releases are tag-based:** push a `v*` tag and the release workflow builds `ytms.app`, writes the
  release notes and publishes a GitHub Release with the `.dmg` and the `ytms.zip` the installer and the
  in-app updater use.

  ```sh
  git tag v0.1.0 && git push origin v0.1.0
  ```

- **Website:** [`site/`](site) (Astro), served at [ytms.kasvith.me](https://ytms.kasvith.me).

## License

Released under the [MIT License](LICENSE). © 2026 Kasun Vithanage.

YouTube Music is a trademark of Google LLC. ytms is an independent project, not affiliated with or
endorsed by Google or YouTube.
