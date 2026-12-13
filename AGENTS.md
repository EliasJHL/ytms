# AGENTS.md

Guidance for coding agents in this repository. This file is the source of truth; `CLAUDE.md` only
points here.

## What this is

**ytms** is a native macOS client for YouTube Music, in pure Swift: SwiftPM, SwiftUI (AppKit only
where SwiftUI can't), **no third-party dependencies**. Deployment target is **macOS 15**; releases ship
an app for Apple silicon and one for Intel (`package.sh --intel`); it's designed for macOS 26. A macOS 26 API
goes behind `if #available(macOS 26, *)` with a macOS 15 fallback (Style.swift's `glassCircle()`), or gets one
path for both (`observeChanges` for `Observations`, `SignInWebView` for `WebView`). `PLAN.md` is the design
doc and roadmap; the clickable design is the canvas linked there.

`../ytm-rs` (GPL-3.0) is a **protocol reference only**: reuse facts (endpoints, headers, client
ids, itags), never translate its code.

## Commands

```bash
swift build                 # compile; the source of truth
swift test                  # Swift Testing; YTMKit tests run offline against recorded fixtures
swift run ytms              # launch the app unbundled (no Dock identity; its title bar is an old app's: see package.sh)
./scripts/package.sh        # build release + assemble and ad-hoc sign dist/ytms.app (--open to launch)
./scripts/package.sh --debug --open   # debug app dist/ytms-dev.app (com.kasvith.ytms.dev), dev harness
./scripts/lint.sh          # CI's lint: the SwiftLint .swiftlint.yml pins, strict (a warning fails)
```

- **Layout:** `Sources/YTMKit` (protocol, no UI), `Sources/ytms` (the app), `Tests/YTMKitTests`;
  `Sources/ytmsWidgets` (desktop widgets) and `Sources/WidgetShared` (shared with the app), below.
- **Site** (ytms.kasvith.me) is a self-contained Astro + pnpm project in `site/` (see
  `site/README.md`); never add JS tooling to the repo root. `site/public/install.sh` is the
  `curl | sh` installer/updater; it verifies `ytms.zip.sha256`.
- **CI/Release:** `ci.yml` (build + test + lint, skips `site/**`); `release.yml` on a `v*` tag builds
  `ytms.app` for Apple silicon and for Intel (one `swift build` makes both, in parallel), git-cliff notes, a
  GitHub Release (a DMG for each, plus the stable `ytms.zip` and `ytms-intel.zip` with their `.sha256`), commits
  `CHANGELOG.md` (`[skip ci]`) and POSTs the `CF_DEPLOY_HOOK` secret so the site rebuilds.
  `site.yml` POSTs the same hook on any main push that touches `site/**`.
- **Commits** are conventional (`feat:`, `fix:`, `perf:` reach the notes; `docs/chore/ci/build/
  refactor/style/test` don't; `*(site)` scopes are left out of app release notes).
- **Dev harness:** debug builds serve an MCP server on 127.0.0.1:47811 (`Sources/ytms/Dev/`), registered
  as `ytms-dev` in `.mcp.json`: `app_state` (player, decks, account, the `devLog` timeline), `search`, `play`,
  `control`. Use it to see what the running app is doing. It never returns credentials or the account's name.
- **Diagnostic log** (`Sources/ytms/Diagnostics/`): `devLog` runs in release builds too. It only hands the line to
  `DiagnosticLog`'s utility queue, which redacts it (URL queries, the home folder, emails, `PL…` playlists, the saved
  accounts' names, handles and IDs) and appends it to `Application Support/ytms/Logs/<bundle id>.log` (3 days, 5 MB).
  Mark a song with `loggedSong` or `QueueItem.logged`; never log searches, names or playlist titles. Settings ›
  Advanced copies it as a JSON report (`DiagnosticReport`).
- **Updates** (`Sources/ytms/Updates/`): `UpdateChecker` GETs the `kasvith/ytms` releases list at launch, then
  every 5 minutes (default), hourly, daily or weekly (Settings › General), against `CFBundleShortVersionString`
  (nil under `swift run` → off). A newer tag shows in the menu bar panel, dots its icon until seen and posts one
  notification; each opens the update window (git-cliff notes since this version). `UpdateInstaller` fetches
  that version's `ytms.zip`, checks `.sha256`, bundle id, version and `codesign --verify --strict`, swaps it in,
  relaunches. To see it, run `VERSION=0.0.0 ./scripts/package.sh --open` (an ad-hoc build may get notifications
  only from `/Applications`).
- **Widgets** (`Sources/ytmsWidgets`): a SwiftPM executable linked with `-e _NSExtensionMain` that package.sh
  wraps as `Contents/PlugIns/ytmsWidgets.appex` (sandboxed, signed before the app). The app's `DesktopWidgets`
  writes a `WidgetSnapshot` plus small covers to `~/Library/Application Support/ytms/Widgets`, which the extension
  may read through a sandbox exception (not an app group, so ad-hoc builds work too), and reloads the timelines.
  The buttons are `AudioPlaybackIntent`s in `Sources/WidgetShared`, so they run in the app's process;
  package.sh makes their `Metadata.appintents` with Xcode's `appintentsmetadataprocessor`.
- **No warnings.** Every target treats compiler warnings as errors (Package.swift's `strict`), and lint.sh runs
  SwiftLint `--strict`, so a warning fails `swift build` here and CI's build, test and lint jobs. Fix it where it
  shows up, before committing. Silence one only where the fix is worse, with a comment saying why (Player.swift's
  `file_length`: splitting it would undo the queue's `private(set)`).
- **Tests never hit the network.** Parsers run against real responses saved under
  `Tests/YTMKitTests/Fixtures/`; live checks are opt-in (`YTMS_LIVE=1 swift test`).

## Swift 6 strict concurrency

Swift 6 language mode. Don't capture a mutable `var` in a `@Sendable`/`Task` closure (snapshot to a
`let`); keep YTMKit types `Sendable`; UI state is `@MainActor @Observable`.

## Title bar (decided on the canvas's Whole app › Title bar board, 2026-12-09)

- **One line.** The bar's centre is the window buttons' (close, minimise, zoom: y 19–33, centre 26), as macOS 26
  draws a toolbar: `WindowChrome.topInset = 26 - toolbarHeight / 2`. Everything in it (sidebar button, Back/Forward,
  the player, Settings, account) sits on that line, sidebar shown or hidden, windowed or full screen. Don't nudge a
  single control to meet the buttons, and don't move the buttons down to the bar: macOS puts them back on every
  resize and full-screen change, and every other window keeps them at 26.
- **Sidebar button.** Hidden: in the bar after the window buttons (`TopBar.hiddenSidebarLeadingInset`), on glass.
  Shown: the panel's top right. The shortcut is View › Hide Sidebar ⌃⌘S (a focused `showsSidebar` binding),
  not one on the button.
- **No `.toolbarVisibility(.visible, for: .windowToolbar)`.** It held the full-screen toolbar band down, so
  `FullScreenReveal.isShown` was always true and things meant to move with the menu bar never did.
- **Now Playing's Close** is a toolbar item after the window buttons; in full screen it is the header's, shown at rest
  and fading as the menu bar brings the window buttons down.
