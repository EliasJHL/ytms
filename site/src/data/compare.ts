import { anonymousStreams, opusStreams, minMacOS, shipped } from './site';
// The "X alternative" pages (src/pages/[app]-alternative.astro). One shared axis with ytms's column, and one
// column plus hand-written framing per competitor, so every page says something true and specific. Check every
// claim against the competitor's own docs (Google's help, the project's README) and keep the sources below
// current; say plainly where the other app does more.
//   YouTube Music: support.google.com/youtubemusic (answers 6313540, 9231765, 6313535)
//   Pear Desktop: github.com/pear-devs/pear-desktop (README, src/plugins)
//   ytm-rs: github.com/grapedjuice/ytm-rs (README)
//   YouTube Music Desktop App: github.com/ytmdesktop/ytmdesktop (README, v2.0.0 and v2.1.0 release notes)
//   Kaset: github.com/sozercan/kaset (README, docs/playback.md, v0.8.1 release notes)

export const features: { id: string; label: string; ytms: string }[] = [
  { id: 'kind', label: 'What it is', ytms: 'A native Mac app in Swift and SwiftUI, with no web view' },
  { id: 'platforms', label: 'Runs on', ytms: `macOS ${minMacOS} or later, on Apple silicon or Intel` },
  { id: 'crossfade', label: 'Crossfade', ytms: '1 to 12 seconds, with Equal power, Linear or S-curve; albums stay gapless' },
  { id: 'lyrics', label: 'Lyrics', ytms: 'Synced line by line, from LRCLib or YouTube Music' },
  { id: 'offline', label: 'Downloads', ytms: 'Songs, albums and playlists, to play offline' },
  { id: 'mac', label: 'On the Mac', ytms: 'Liquid Glass, a toolbar player like Music’s, a menu bar player, a mini player, a Dock menu, Control Center and AirPlay' },
  { id: 'extras', label: 'Extras', ytms: 'Discord status, sleep timer, notifications, playback speed' },
  { id: 'price', label: 'Price and license', ytms: 'Free and open source, MIT' },
];

export interface Competitor {
  /** URL slug: the page is /<slug>-alternative/. */
  slug: string;
  name: string;
  title: string;
  description: string;
  h1: string;
  lede: string;
  /** The "who each one is for" section: a heading and its paragraphs. */
  keep: { heading: string; body: string[] };
  faqs: { q: string; a: string }[];
  /** The competitor's column, keyed by feature id. */
  values: Record<string, string>;
  source: string;
}

export const comparePath = (c: Competitor) => `/${c.slug}-alternative/`;

export const competitors: Competitor[] = [
  {
    slug: 'youtube-music-web',
    name: 'YouTube Music on the web',
    title: 'A YouTube Music desktop app for Mac, not a browser tab | ytms',
    description:
      'On a Mac, YouTube Music is a website, in a tab or a web app. ytms is a free, open-source native Mac app for it, with crossfade, offline downloads and a menu bar player.',
    h1: 'YouTube Music as a real Mac app, not a tab',
    lede:
      'Google makes YouTube Music for the web on computers: a tab in Chrome, Firefox, Safari or Edge, or the same website installed as a web app. It works, but it’s a web page. ytms is a native Mac app for the same account and the same music, with the things a web page can’t do.',
    keep: {
      heading: 'Keep the website for any computer. Use ytms on your Mac.',
      body: [
        'The website is the official YouTube Music, on any computer with a browser, and it gets Google’s new features first. Nothing to install.',
        'ytms is for the Mac you use every day. It crossfades between songs and keeps albums gapless, which YouTube Music doesn’t do. It downloads songs, albums and playlists to play offline, which Google keeps to its phone and tablet apps. And it lives in macOS: the menu bar, the Dock, Control Center, AirPlay, a mini player, and Liquid Glass.',
        'You sign in with the same Google account, and your likes, playlists and history are the same in both.',
      ],
    },
    faqs: [
      { q: 'Is there an official YouTube Music app for Mac?', a: 'No. Google offers YouTube Music on computers as a website, which Chrome can install as a web app. ytms is an unofficial native app.' },
      { q: 'Do my playlists and likes carry over?', a: 'Yes. ytms signs in to your own YouTube Music account, so your library, likes, playlists and history are the same' + (shipped('0.0.6') ? ', and what you play in ytms goes into your YouTube Music history.' : '.') },
      { q: 'Does ytms need YouTube Music Premium?', a: opusStreams ? 'No. Every song streams as Opus where YouTube has it, otherwise as AAC at 128 kbps, with or without Premium; Premium unlocks the songs that are only for Premium members.' : anonymousStreams ? 'No. Every song streams as AAC at 128 kbps, with or without Premium; Premium unlocks the songs that are only for Premium members.' : 'No, but it’s built around it: with Premium, songs stream as AAC at 256 kbps; without, at 128 kbps.' },
    ],
    values: {
      kind: 'The music.youtube.com website, in a tab or installed as a web app from Chrome or Safari',
      platforms: 'Chrome, Firefox, Safari and Edge, on any computer',
      crossfade: 'No',
      lyrics: 'A Lyrics tab',
      offline: 'No: Google’s downloads are for its phone and tablet apps',
      mac: 'A web page in a window: no menu bar player or Dock menu',
      extras: 'YouTube Music’s own features, nothing added',
      price: 'Free with ads, or YouTube Music Premium',
    },
    source: 'https://support.google.com/youtubemusic/answer/9231765?hl=en&co=GENIE.Platform%3DDesktop',
  },
  {
    slug: 'pear-desktop',
    name: 'Pear Desktop',
    title: 'A Pear Desktop alternative for Mac, native and without Electron | ytms',
    description:
      'Pear Desktop wraps the YouTube Music website in Electron, with plugins. ytms is a free, open-source YouTube Music app written natively for macOS in Swift.',
    h1: 'A Pear Desktop alternative, native to the Mac',
    lede:
      'Pear Desktop, the app once called th-ch/youtube-music, puts the YouTube Music website in an Electron window and adds plugins for crossfade, lyrics, downloads and more. ytms takes the other road: no website inside, but a Mac app written in Swift, with the features built in.',
    keep: {
      heading: 'Pear Desktop goes everywhere. ytms is made for the Mac.',
      body: [
        'Pear Desktop runs on Windows, macOS and Linux, and its plugins go further than ytms in places: an equalizer, SponsorBlock, scrobbling and a downloader that saves audio files. If you need any of those, or you’re not on a Mac, it’s a good choice.',
        'ytms is for a Mac running macOS ' + minMacOS + ' or later. Its interface is SwiftUI, not a web page, so it looks and behaves like a Mac app: Liquid Glass, a player in the toolbar like Music’s, a menu bar player, a Dock menu, Control Center and AirPlay. Crossfade, gapless albums, synced lyrics and offline downloads are part of the app rather than plugins.',
      ],
    },
    faqs: [
      { q: 'Is Pear Desktop the same as th-ch/youtube-music?', a: 'Yes. The project was renamed Pear Desktop in September 2025 and moved to github.com/pear-devs/pear-desktop; the old address redirects there.' },
      { q: 'Does ytms use Electron or a web view?', a: 'No. ytms is written in Swift with SwiftUI and Apple’s frameworks, and plays audio with AVFoundation.' },
      { q: 'Does ytms run on Windows or Linux?', a: `No. ytms is Mac only: macOS ${minMacOS} or later, on Apple silicon or Intel.` },
    ],
    values: {
      kind: 'An Electron app that wraps the YouTube Music website, with plugins',
      platforms: 'Windows, macOS (Intel and Apple silicon) and Linux',
      crossfade: 'A Crossfade plugin, marked beta',
      lyrics: 'A Synced Lyrics plugin, with providers like LRCLib',
      offline: 'A Downloader plugin that saves MP3 or the source audio',
      mac: 'The YouTube Music website’s design, in an app window',
      extras: 'Plugins: equalizer, Discord Rich Presence, SponsorBlock, scrobbling, picture-in-picture and more',
      price: 'Free and open source, MIT',
    },
    source: 'https://github.com/pear-devs/pear-desktop',
  },
  {
    slug: 'ytm-rs',
    name: 'ytm-rs',
    title: 'A ytm-rs alternative for Mac, built with SwiftUI | ytms',
    description:
      'ytm-rs is a cross-platform YouTube Music app written in Rust. ytms is a free, open-source YouTube Music app written in Swift for macOS only, with Liquid Glass and the menu bar.',
    h1: 'A ytm-rs alternative, made only for the Mac',
    lede:
      'ytm-rs and ytms both play YouTube Music without a web browser inside. ytm-rs is written in Rust and draws its own interface with egui, the same on Windows, macOS and Linux. ytms is written in Swift with SwiftUI, for macOS alone, so it looks and works like the rest of your Mac.',
    keep: {
      heading: 'ytm-rs does more. ytms feels like a Mac app.',
      body: [
        'ytm-rs has more features today: a 10-band equalizer, word-by-word lyrics with translations, a crossfade that starts where a song’s music ends, Listen together, Spotify playlist transfer, Last.fm and ListenBrainz scrobbling, and 30 themes. It runs on Windows and Linux, and on Macs back to macOS 11. If you want those, use it.',
        'ytms is for people who want their music app to be a Mac app. Its interface is SwiftUI, so it uses the Mac’s own controls, Liquid Glass, the toolbar, the menu bar, the Dock menu and Control Center, and follows your Mac’s appearance and accessibility settings. It’s MIT licensed; ytm-rs is GPL-3.0.',
      ],
    },
    faqs: [
      { q: 'Are ytms and ytm-rs related?', a: 'No, they’re separate projects by different people. Both are open source and talk to YouTube Music directly, without a web view for the interface.' },
      { q: 'Which one should I use on an older Mac?', a: 'ytm-rs, if your Mac can’t run macOS ' + minMacOS + '. ytms needs macOS ' + minMacOS + ' or later, on Apple silicon or Intel; ytm-rs has builds for Intel and Apple silicon Macs on macOS 11 or later.' },
      { q: 'Is either one notarized?', a: 'No. Neither is notarized, so macOS blocks the first launch of a copy downloaded in a browser until you clear its quarantine flag. ytms’s Terminal install avoids that, because curl doesn’t add the flag.' },
    ],
    values: {
      kind: 'A native app written in Rust, drawing its own interface with egui; no web browser inside',
      platforms: 'Windows, macOS 11 or later (Intel and Apple silicon) and Linux',
      crossfade: 'Crossfade that starts where a song’s music ends, and gapless playback',
      lyrics: 'Word-by-word karaoke lyrics from the Better Lyrics sources, with romanization and translations',
      offline: 'Saves songs as tagged .m4a or .opus files with cover art',
      mac: 'Its own egui interface, the same on every platform, with 30 themes; AirPlay and system media controls',
      extras: '10-band equalizer, Listen together, Spotify transfer, Last.fm, ListenBrainz, Discord, SponsorBlock, song recognition',
      price: 'Free and open source, GPL-3.0',
    },
    source: 'https://github.com/grapedjuice/ytm-rs',
  },
  {
    slug: 'ytmdesktop',
    name: 'ytmdesktop',
    title: 'A YouTube Music Desktop App (ytmdesktop) alternative for Mac | ytms',
    description:
      'YouTube Music Desktop App (ytmdesktop) wraps the YouTube Music website in Electron. ytms is a free, open-source YouTube Music app written natively for macOS in Swift.',
    h1: 'A ytmdesktop alternative, native to the Mac',
    lede:
      'YouTube Music Desktop App, or ytmdesktop, loads the YouTube Music website in an Electron window and adds Discord status, Last.fm, a remote-control API and more. ytms takes the other road: no website inside, but a Mac app written in Swift, with crossfade, gapless albums and offline downloads built in.',
    keep: {
      heading: 'ytmdesktop runs everywhere. ytms is made for the Mac.',
      body: [
        'ytmdesktop runs on Windows, Linux and macOS, and does things ytms doesn’t: Last.fm scrobbling, custom CSS, global shortcuts, and a Companion Server that lets other apps and devices control it. If you need those, or you’re not on a Mac, it’s a good choice.',
        'ytms is for a Mac running macOS ' + minMacOS + ' or later, Apple silicon or Intel. Its interface is SwiftUI, not a web page, so it uses the Mac’s own controls, Liquid Glass, the menu bar, the Dock menu, Control Center and AirPlay. It crossfades between songs, keeps albums gapless and downloads music to play offline, none of which ytmdesktop’s documentation lists. It’s MIT licensed; ytmdesktop is GPL-3.0.',
      ],
    },
    faqs: [
      { q: 'Is YouTube Music Desktop App made by Google?', a: 'No. YouTube Music Desktop App (ytmdesktop) is an unofficial, open-source app by independent developers, as ytms is. Google makes no YouTube Music app for computers.' },
      { q: 'Is ytmdesktop the same as Pear Desktop?', a: 'No. Pear Desktop, once called th-ch/youtube-music, is a separate Electron app for YouTube Music, with plugins.' },
      { q: 'Why does macOS say ytmdesktop is damaged?', a: 'Its release notes say the Mac app isn’t signed or notarized, so macOS blocks it at first. ytms isn’t notarized either, but its Terminal install avoids the block, because curl doesn’t add the quarantine flag a browser download gets.' },
    ],
    values: {
      kind: 'An Electron app that loads the YouTube Music website and hooks into it',
      platforms: 'Windows, macOS (Intel and Apple silicon) and Linux',
      crossfade: 'None in its documentation',
      lyrics: 'Timed lyrics from YouTube Music, when it has them',
      offline: 'None in its documentation',
      mac: 'The YouTube Music website’s design in an app window, with a miniplayer; its macOS media controls are “far more experimental”',
      extras: 'Discord Rich Presence, Last.fm, a Companion Server remote-control API, custom CSS, global shortcuts, sleep timer, notifications',
      price: 'Free and open source, GPL-3.0',
    },
    source: 'https://github.com/ytmdesktop/ytmdesktop',
  },
  {
    slug: 'kaset',
    name: 'Kaset',
    title: 'A Kaset alternative for Mac: YouTube Music with crossfade and downloads | ytms',
    description:
      'Kaset is a Swift app that plays YouTube Music through a hidden web view. ytms is a free, open-source Swift app that plays audio itself, with crossfade, gapless albums and offline downloads.',
    h1: 'A Kaset alternative that plays the music itself',
    lede:
      'Kaset and ytms are both YouTube Music apps for the Mac written in Swift and SwiftUI. Kaset plays through a hidden YouTube Music web page, in WebKit. ytms has no web page inside: it plays the audio itself, with AVFoundation, and crossfades, keeps albums gapless and downloads music to play offline.',
    keep: {
      heading: 'Kaset adds YouTube and Apple Intelligence. ytms is about the music.',
      body: [
        'Kaset does things ytms doesn’t: YouTube videos alongside the music, a 6-band equalizer, Last.fm scrobbling, Apple Intelligence features on macOS 26, and Shortcuts, Siri, Spotlight and AppleScript. If you want those, it’s a good choice.',
        'ytms crossfades between songs, keeps albums gapless and downloads songs, albums and playlists to play offline, none of which Kaset’s documentation lists. It also has a menu bar player, desktop widgets and Discord status. Both are MIT licensed.',
      ],
    },
    faqs: [
      { q: 'Is Kaset a native app?', a: 'Its interface is Swift and SwiftUI, but its documentation says it plays music through a hidden web view that keeps the YouTube Music website running. ytms plays audio with AVFoundation, and uses a web view only for Google’s sign-in page.' },
      { q: 'Which macOS do they need?', a: `ytms needs macOS ${minMacOS} or later on Apple silicon. Kaset needs macOS 15.4 or later, and macOS 26 for its Apple Intelligence features.` },
      { q: 'Are Kaset and ytms notarized?', a: 'No. Kaset’s README says it isn’t signed or notarized, and ytms isn’t notarized either. ytms’s Terminal install avoids the Gatekeeper block, because curl doesn’t add the quarantine flag a browser download gets.' },
    ],
    values: {
      kind: 'A Swift and SwiftUI app that plays music through a hidden YouTube Music web view, in WebKit',
      platforms: 'macOS 15.4 or later; Apple Intelligence features need macOS 26',
      crossfade: 'None in its documentation',
      lyrics: 'Plain and synced lyrics, highlighted line by line, with AI explanations',
      offline: 'None in its documentation',
      mac: 'Liquid Glass player bars, Control Center, media keys, a Dock menu, Shortcuts, Siri, Spotlight and AppleScript',
      extras: '6-band equalizer, smart shuffle, Last.fm, Apple Intelligence, a YouTube mode, uBlock Origin Lite and SponsorBlock',
      price: 'Free and open source, MIT',
    },
    source: 'https://github.com/sozercan/kaset',
  },
];
