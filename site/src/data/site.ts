// Everything the pages, /llms.txt and /llms-full.txt say about ytms. Keep it true to the released app: claim
// only what the latest release does (check Sources/ and CHANGELOG.md), and don't mention milestones or what's
// planned.

import { readFile } from 'node:fs/promises';
import type { ImageMetadata } from 'astro';
import { getImage } from 'astro:assets';

// Every release, parsed from the git-cliff CHANGELOG.md at build time (newest first), so a rebuild after a
// release picks it up. Read twice, the newer kept: the checkout's own copy (the build runs in site/), which a
// release's rebuild has the moment release.yml commits it, while raw.githubusercontent.com may serve the old
// one for 5 minutes; and GitHub's, for a local checkout that hasn't pulled. Neither found just hides the
// version, "What's new" and the changelog's entries rather than breaking the build. Only the groups users
// notice are kept, not Documentation, Refactor and the like, and git-cliff's `*(scope)*` prefixes go.
const userFacingGroups = ['Features', 'Bug Fixes', 'Performance', 'Security'];
export interface Release {
  version: string;
  date: string;
  groups: { name: string; items: string[] }[];
  /** Every item, features first. */
  notes: string[];
}

export function parseChangelog(text: string): Release[] {
  return text
    .split(/^## /m)
    .map((block) => {
      const head = block.match(/^\[(\d+\.\d+\.\d+)\] - (\d{4}-\d{2}-\d{2})/);
      if (!head) return undefined;
      const groups = block
        .split(/^### /m)
        .slice(1)
        .map((g) => ({ name: g.split('\n')[0].trim(), items: [...g.matchAll(/^- (.+)$/gm)].map((m) => m[1].replace(/^\*\(.+?\)\* /, '')) }))
        .filter((g) => userFacingGroups.includes(g.name) && g.items.length)
        .sort((a, b) => userFacingGroups.indexOf(a.name) - userFacingGroups.indexOf(b.name));
      return { version: head[1], date: head[2], groups, notes: groups.flatMap((g) => g.items) };
    })
    .filter((r): r is Release => !!r);
}

/** Compares x.y.z versions: negative, zero or positive. */
const compareVersions = (x: string, y: string) => {
  const a = x.split('.').map(Number), b = y.split('.').map(Number);
  return a[0] - b[0] || a[1] - b[1] || a[2] - b[2];
};

async function fetchReleases(): Promise<Release[]> {
  const [local, remote] = await Promise.all([
    readFile('../CHANGELOG.md', 'utf8').then(parseChangelog, () => []),
    fetch('https://raw.githubusercontent.com/kasvith/ytms/main/CHANGELOG.md')
      .then((res) => (res.ok ? res.text() : ''))
      .then(parseChangelog, () => []),
  ]);
  if (!local[0]) return remote;
  if (!remote[0]) return local;
  return compareVersions(local[0].version, remote[0].version) >= 0 ? local : remote;
}

export const releases = await fetchReleases();
export const release: Release | undefined = releases[0];
// From 0.0.6 every song streams anonymously as AAC at 128 kbps (before, Premium streamed 256 kbps), and plays reach
// YouTube Music History (before, the reports never landed).
export const anonymousStreams = shipped('0.0.6');
// From 0.0.16 songs stream as Opus (itag 251) where YouTube has it, AAC at 128 kbps otherwise; downloads stay AAC.
export const opusStreams = shipped('0.0.16');
// It runs on macOS 15 and later: Liquid Glass on macOS 26, frosted materials on 15.
export const minMacOS = '15';
// Whether the latest release has version v. A feature or card tagged `since` stays off the site (and llms.txt)
// until the changelog has that version, so it goes live with the release's rebuild, not before.
export function shipped(v?: string): boolean {
  if (!v) return true;
  return !!release && compareVersions(release.version, v) >= 0;
}
/** The first release's date, for "published" in structured data. */
export const firstReleased = releases.at(-1)?.date;

export const site = {
  name: 'ytms',
  url: 'https://ytms.kasvith.me',
  title: 'ytms: a native YouTube Music app for Mac',
  description:
    'ytms is a free, open-source YouTube Music app for Mac, written in pure Swift, with crossfade, gapless albums, synced lyrics, offline downloads and Liquid Glass.',
  summary:
    'ytms is a free, open-source, unofficial YouTube Music app for macOS, written in pure Swift with SwiftUI. It crossfades between songs (1 to 12 seconds, with three fade curves) and keeps albums gapless, shows synced lyrics over the album’s moving colours, downloads songs, albums and playlists to play offline, and fits into macOS: media keys, Control Center, AirPlay, a menu bar player, a mini player, a Dock menu and Discord status. It needs macOS ' + minMacOS + ' or later, on an Apple silicon or Intel Mac.',
  keywords: ['YouTube Music', 'YouTube Music app for Mac', 'YouTube Music desktop app', 'YouTube Music client', 'macOS', 'music player', 'crossfade', 'gapless', 'synced lyrics', 'offline downloads', 'Liquid Glass', 'Swift', 'open source'],
  repo: 'https://github.com/kasvith/ytms',
  releases: 'https://github.com/kasvith/ytms/releases',
  download: 'https://github.com/kasvith/ytms/releases/latest',
  plan: 'https://github.com/kasvith/ytms/blob/main/PLAN.md',
  changelog: '/changelog/',
  // curl doesn't add the quarantine flag a browser download gets, so this skips the Gatekeeper block.
  install: 'curl -fsSL https://ytms.kasvith.me/install.sh | sh',
  author: { name: 'Kasun Vithanage', url: 'https://github.com/kasvith' },
  coffee: 'https://buymeacoffee.com/kasvith',
  legal: 'Not affiliated with Google or YouTube. YouTube Music is a trademark of Google LLC.',
  // The README's Important note, word for word; shown above every page's footer.
  disclaimer: 'ytms is not affiliated with, endorsed by, or connected to YouTube or Google in any way. Use it at your own discretion.',
};

// The big feature rows on the landing page, each with its own replica. `since`: the release that brought it
// (see shipped); while that release is the latest, the row says “New in …”.
export const features = ([
  {
    id: 'crossfade',
    title: 'Crossfade between every song',
    // Smart crossfade came in 0.0.5; before that the row reads as it did. `updated`: "New in 0.0.5" while that's the latest.
    updated: '0.0.5',
    body: shipped('0.0.5')
      ? 'ytms fades each song into the next, over 1 to 12 seconds. Smart, the default, finds where the music really ends and finishes the fade there, so a long silent outro never leaves dead air, and it skips the next song’s silent start. Equal power, Linear or S-curve sets how the two hand over, and Match loudness evens out every song first, so the next one never jumps out at you.'
      : 'ytms fades each song into the next, over 1 to 12 seconds, and you pick how: Equal power keeps the sound steady through the fade, Linear hands over in a straight line, S-curve holds each song longer and swaps in the middle. Match loudness evens out every song first, so the next one never jumps out at you.',
    points: shipped('0.0.5')
      ? ['1 to 12 seconds, with Equal power, Linear or S-curve', 'Smart skips silent outros and intros, or pick Fixed time', 'Every song at the same perceived loudness', 'On or off from the menu bar and the Dock']
      : ['1 to 12 seconds, with Equal power, Linear or S-curve', 'Every song at the same perceived loudness', 'On or off from the menu bar and the Dock'],
  },
  {
    id: 'gapless',
    title: 'Albums stay gapless',
    body: 'Live records and concept albums play the way they were mastered: songs from the same album, in order, run straight into each other with no fade. Skip by hand and you get a quick 0.8-second fade instead of a hard cut.',
  },
  {
    id: 'lyrics',
    title: 'Synced lyrics on living artwork',
    body: 'Now Playing fills the window with the album’s own colours, drifting slowly behind lyrics that follow the song line by line, from LRCLib or YouTube Music. Pick the source and the text size in Settings › Lyrics, and see ' + (shipped('0.0.16') ? 'the song’s YouTube comments and related songs, playlists and artists a tab away. Sort comments by Top or Newest, like them, reply in place, and a time in a comment plays the song from there.' : 'related songs, playlists and artists a tab away.'),
  },
  {
    id: 'macos',
    title: 'At home everywhere in macOS',
    body: 'ytms plugs into the same parts of macOS that Apple’s own Music app uses, not look-alikes of them, so your media keys, AirPods, Control Center and AirPlay work the way you expect, and the player is never more than a click away.',
  },
  {
    id: 'resume',
    since: '0.0.3',
    title: 'Pick up where you left off',
    body: 'ytms opens on the song and queue you were playing, paused at the same moment. Home starts with Recently played: ' + (shipped('0.0.8') ? 'the songs, playlists and artists you played' : 'the albums, playlists and artists you played from') + ', newest first. And search suggests as you type.',
    points: ['Reopens paused, right where you stopped', 'Recently played on Home, kept for each account', 'Suggestions as you type (⌘F): your recent searches, then YouTube Music’s, then the top artists, albums and songs'],
  },
  {
    id: 'mini',
    since: '0.0.2',
    title: 'A mini player you can keep',
    body: 'Press ⌥⌘M and ytms becomes a small window: the album cover, the cover with Up Next or the lyrics under it, or a strip for a corner of the screen. It stays above your other windows and on every Space.',
    points: ['Three shapes, from its ⋯ menu or a right-click', 'Keep on Top and Show on All Spaces, on by default', 'Quit in it, and ytms opens as the mini player'],
  },
  {
    id: 'widgets',
    since: '0.0.5',
    title: 'Now Playing on your desktop',
    body: 'Add the Now Playing widget from Edit Widgets on the desktop, or from Notification Center. Small shows the cover, the song and play/pause. Medium adds a moving progress bar with previous and next. Large adds Like and the next four songs in Up Next: click one to play it.',
    points: ['Small, Medium and Large', 'Keeps up with every song change, with no lag', 'Shows nothing about your account'],
  },
  {
    id: 'playlists',
    since: '0.0.11',
    title: 'Save to a playlist from anywhere',
    body: 'Click the + beside Like in the player, Now Playing, the mini player or the menu bar, or press ⇧⌘S. Your playlists open with the recent ones first and a checkmark on those that already have the song: a click adds it or takes it out, and a banner says what changed, with Undo. Choose several songs in a list, as in Finder, and save them all at once.',
    points: ['Choose songs as in Finder: click, ⇧-click, ⌘-click or ⌘A', 'Songs already in a playlist aren’t added twice', 'New Playlist… with ⌘N, the sidebar’s + or in the popover, and Save Queue as Playlist… in Up Next'],
  },
  {
    id: 'builder',
    since: '0.0.12',
    title: 'Build your own playlists',
    body: 'Drag songs onto one of your playlists in the sidebar from a song list, a card, History' + (shipped('0.0.14') ? ', Up Next' : '') + ' or the cover that’s playing. On the playlist, drag rows by their handles, several at once, or use Move Up (⌥⌘↑) and Move Down (⌥⌘↓); ⌫ takes songs out and ⌘Z puts them back. The pencil beside Shuffle changes the name, the description and who can see it, and Add Songs searches YouTube Music, with its suggestions for the playlist.',
    points: ['Every change shows at once, while YouTube Music catches up', 'Sort by YouTube Music’s own orders, saved on the playlist', 'Rename, Copy Link, Share or Delete Playlist… from its row in the sidebar'],
  },
  {
    id: 'artists',
    since: '0.0.12',
    title: 'Artists, channels and podcasts',
    body: 'An artist’s page puts their latest video big beside Top songs, with the next ones under them. Labels, podcasters and YouTubers get a page of their own: the channel’s banner across the top, Subscribe, and its latest episodes first. A podcast’s page lists its episodes with their lengths, under the channel that makes it, and an episode or a channel’s video plays on its own, with Autoplay after it.',
    points: ['Top songs beside the latest video, shown big', 'A channel’s banner, Latest episodes and videos', 'Podcast episodes play like songs, credited to their channel'],
  },
  {
    id: 'live',
    since: '0.0.13',
    title: 'Live streams, shown live',
    body: 'A live stream, a 24/7 radio or a set as it’s broadcast, shows a red LIVE where a song shows its times: in Now Playing, the floating bar and the sidebar player, the mini player and the desktop widgets. In the toolbar and the menu bar, where there’s less room, it’s a red dot before the artist. Its bar sits full, as there’s nothing to seek, and Control Center shows it as live.',
    points: ['LIVE where a song shows its times', 'A red dot before the artist where room is short', 'Control Center shows it as live'],
  },
  {
    id: 'links',
    since: '0.0.11',
    title: 'Play any YouTube link',
    body: 'Paste a YouTube or YouTube Music link into Search (⌘F, then ⌘V) and what it points to comes up first: ↩ plays a song or video, or opens an album, playlist or artist. File › Open Link… (⌘U) shows what a link is before it plays, or drag one in from Safari, Messages or Slack: onto the page to play it, onto Up Next to queue it' + (shipped('0.0.14') ? ', or onto one of your playlists to add its songs' : '') + '. A link with a time starts there, so a DJ set shared at 47:12 plays from 47:12.',
    points: ['Songs, videos, Shorts, live streams, albums, playlists, artists and mixes', 'From music.youtube.com, youtube.com and youtu.be', 'A link that can’t play says why: private, removed or not available in your country'],
  },
] as { id: string; since?: string; updated?: string; title: string; body: string; points?: string[] }[]).filter((f) => shipped(f.since));

// Where ytms plugs into macOS.
export const integrations: { title: string; body: string }[] = [
  { title: 'Media keys and Control Center', body: 'Play, pause and skip from the keyboard, AirPods and Control Center.' },
  { title: 'AirPlay', body: 'Send music to speakers and TVs from the player.' },
  { title: 'Menu bar', body: 'What’s playing, Up Next, crossfade and a sleep timer.' },
  { title: 'Mini player', body: 'The cover, the cover with Up Next or lyrics, or a strip, on top and on every Space.' },
  { title: 'Dock menu', body: 'Play, skip, like, start a radio and switch crossfade from the Dock.' },
  { title: 'Notifications', body: 'A notification when the song changes, if you want one.' },
  { title: 'Discord', body: 'Show what you’re listening to on your Discord profile.' },
  { title: 'Keyboard first', body: 'Space to play, ⌘→ and ⌘← to skip, ⌘F to search, ⇧⌘N for Now Playing.' },
];

// The "Native all the way down" tiles, in the bento's order (Native.astro); `since` as for features.
// `short` is the tile's line; llms.txt has the full `body`.
export const highlights = ([
  { icon: 'glass', title: 'Liquid Glass, or not', body: 'The sidebar, toolbar, player and panels are Liquid Glass and pick up the artwork behind them (on macOS 15, a frosted material). Prefer solid? One switch in Settings › Appearance turns it off, and Reduce Transparency does too.', short: 'The sidebar, toolbar and player are Liquid Glass and pick up the artwork behind them. Prefer solid? One switch in Settings › Appearance, or Reduce Transparency.' },
  { icon: 'layout', title: 'Three player styles', body: 'A capsule in the toolbar, like Music (the default), a glass bar floating at the bottom, or a card in the sidebar, picked in Settings › Appearance.', short: 'A capsule in the toolbar like Music’s, a floating bar, or a card in the sidebar.' },
  opusStreams
    ? { icon: 'wave', title: 'Your account stays out of it', body: 'Songs stream anonymously as Opus at about 130 kbps where YouTube has it, otherwise as AAC at 128 kbps, through AVFoundation, with AirPlay and background audio built in. ytms uses your sign-in only for songs that need it, like Premium-only ones, and to keep your history.', short: 'Songs stream anonymously, as Opus where YouTube has it. Your sign-in is used only where it’s needed.' }
    : anonymousStreams
    ? { icon: 'wave', title: 'Your account stays out of it', body: 'Songs stream anonymously as AAC at 128 kbps, through AVFoundation, with AirPlay and background audio built in. ytms uses your sign-in only for songs that need it, like Premium-only ones, and to keep your history.', short: 'Songs stream anonymously, as AAC. Your sign-in is used only where it’s needed.' }
    : { icon: 'wave', title: 'Premium sounds like Premium', body: 'Signed in with YouTube Music Premium, songs stream as AAC at 256 kbps, through AVFoundation, with AirPlay and background audio built in. Without Premium, they play at 128 kbps.', short: '256 kbps with Premium, 128 without.' },
  { icon: 'mac', title: 'Follows your Mac', body: 'Light or dark, your accent colour (ytms red with Multicolor), Reduce Motion and Reduce Transparency, all from System Settings, and the theme can be set in the app.', short: 'Light or dark, your accent colour, Reduce Motion and Reduce Transparency, straight from System Settings.' },
  { icon: 'playlist', title: 'Your whole library', body: 'Home, Explore, search, radio and Autoplay, plus your playlists, albums, artists, Liked songs and History. Make playlists and add to them' + (shipped('0.0.6') ? '; what you play goes into your YouTube Music history.' : '.'), short: 'Home, Explore, radio and Autoplay, your playlists, albums, artists, Liked songs and History.' + (shipped('0.0.6') ? ' What you play goes into your YouTube Music history.' : '') },
  { icon: 'download', title: 'Offline downloads', body: 'Download songs, albums and playlists, then play them with no connection, from the Downloads page.', short: 'Songs, albums and playlists, to play with no connection.' },
  { icon: 'expand', since: '0.0.3', title: 'Full screen, nothing in the way', body: 'No band across the top: the glass toolbar stays over the page, and the menu bar slides down when you point at the top. In Now Playing, rest the pointer and the controls fade away.', short: 'No band on top; the menu bar slides down when you point at it.' },
  { icon: 'refresh', title: 'Updates itself', body: 'ytms checks GitHub for a new version and installs it in place, with its release notes. Running the install command again updates it too.', short: 'New versions install in place, with their release notes.' },
  { icon: 'box', title: 'Pure Swift', body: 'SwiftUI and Apple’s own frameworks: no Electron and no web view for the interface, so it starts fast and stays light.', short: 'SwiftUI and Apple’s frameworks. No Electron, no web view.' },
  { icon: 'code', title: 'Open source, MIT', body: 'Every line is on GitHub under the MIT license. No account with us, no server in the middle, no tracking: ytms talks to YouTube Music directly.', short: 'Every line is on GitHub. ytms talks to YouTube Music directly.' },
] as { title: string; body: string; short?: string; icon: string; since?: string }[]).filter((h) => shipped(h.since));

export const faqs: { q: string; a: string }[] = [
  {
    q: 'How do I install ytms?',
    a: `Paste ${site.install} in Terminal. It installs ytms to Applications and opens it. Or download the .dmg for your Mac (Apple silicon or Intel) from GitHub Releases, move ytms to Applications, then run xattr -c /Applications/ytms.app once, because ytms isn’t notarized.`,
  },
  {
    q: 'How do I update ytms?',
    a: 'ytms checks its GitHub releases for a new version and installs it in place, after showing what’s new; it restarts to finish. Running the install command again also updates it.',
  },
  {
    q: 'Is ytms made by Google or YouTube?',
    a: `No. ytms is an independent, unofficial app. ${site.legal}`,
  },
  {
    q: 'Is ytms free?',
    a: 'Yes. ytms is free and open source under the MIT license. You use it with your own YouTube Music account.',
  },
  {
    q: 'Do I need YouTube Music Premium?',
    a: opusStreams
      ? 'No. ytms streams every song anonymously, as Opus where YouTube has it and AAC at 128 kbps otherwise, so Premium doesn’t change the sound. It still unlocks the songs that are only for Premium members.'
      : anonymousStreams
      ? 'No. ytms streams every song anonymously, as AAC at 128 kbps, so Premium doesn’t change the sound. It still unlocks the songs that are only for Premium members.'
      : 'ytms is built around Premium: signed in with Premium, songs stream as AAC at 256 kbps. Without Premium, they play as AAC at 128 kbps.',
  },
  {
    q: 'Which Macs does it run on?',
    a: `macOS ${minMacOS} or later, on a Mac with Apple silicon or Intel, each with its own download. Liquid Glass needs macOS 26; on macOS 15 the glass is a frosted material. There’s no version for iPhone, iPad, Windows or Linux.`,
  },
  {
    q: 'How does crossfade work in ytms?',
    a: 'Settings › Playback › Crossfade sets the length, 1 to 12 seconds, and the curve: Equal power, Linear or S-curve. Songs from the same album, in order, play gapless instead, and Next and Previous fade over 0.8 seconds rather than cutting. Over AirPlay, songs change with a clean cut.',
  },
  {
    q: 'Can I listen offline?',
    a: 'Yes. Download songs, albums and playlists, and they play from your Mac with no connection.',
  },
  {
    q: 'Can I turn off Liquid Glass?',
    a: 'Yes. Settings › Appearance › Liquid Glass swaps the glass for solid surfaces. If Reduce Transparency is on in System Settings, ytms turns glass off for you.',
  },
  {
    q: 'Why isn’t ytms on the Mac App Store?',
    a: 'An unofficial client wouldn’t pass App Review, so ytms is published on GitHub Releases and installed with a Terminal command. It isn’t notarized; curl doesn’t add the quarantine flag that a browser download gets, so the installed app opens without a Gatekeeper warning.',
  },
  {
    q: 'How does ytms handle my account?',
    a: 'You sign in to Google in a window inside the app. ytms keeps the session in your Mac’s Keychain and talks to YouTube Music directly, with no server of ours in between.' + (shipped('0.0.15') ? ' Signed in to more than one account? Switch between them, and their brand channels, from the account picture’s menu.' : ''),
  },
];

// The pictures in the app replicas (src/assets/art/: album covers from Apple's iTunes artwork, the rest from YouTube
// Music's public pages), which Astro turns into WebP at build: `pic('home')` or `pic('ep/<video id>')`, for <Image>.
const art = import.meta.glob<ImageMetadata>('../assets/art/**/*.jpg', { eager: true, import: 'default' });
export function pic(name: string): ImageMetadata {
  const file = art[`../assets/art/${name}.jpg`];
  if (!file) throw new Error(`No picture src/assets/art/${name}.jpg`);
  return file;
}
// Real album covers, shown for illustration in the app replicas. `src` is the picture, for <Image>; `art` is the
// same WebP as a CSS background, so it drops in wherever a replica paints art.
const album = async (t: string, a: string, file: string) => {
  const src = pic(file);
  return { t, a, src, art: `url(${(await getImage({ src })).src}) center/cover` };
};
export const albums = {
  home: await album('Home', 'Marsh', 'home'),
  lailonie: await album('Lailonie', 'Marsh', 'lailonie'),
  surrender: await album('Surrender', 'RÜFÜS DU SOL', 'surrender'),
  solace: await album('SOLACE', 'RÜFÜS DU SOL', 'solace'),
  bloom: await album('Bloom', 'RÜFÜS DU SOL', 'bloom'),
  house: await album('Harry’s House', 'Harry Styles', 'harrys-house'),
  fineLine: await album('Fine Line', 'Harry Styles', 'fine-line'),
  harry: await album('Harry Styles', 'Harry Styles', 'harry-styles'),
  breathing: await album('Breathing', 'Ben Böhmer', 'breathing'),
  goodbye: await album('The Last Goodbye', 'ODESZA', 'last-goodbye'),
  slowRush: await album('The Slow Rush', 'Tame Impala', 'slow-rush'),
  actualLife: await album('Actual Life', 'Fred again..', 'actual-life'),
};
// What every replica is playing: the title track of Marsh's Home.
export const nowPlaying = { t: 'Home', a: 'Marsh', album: albums.home, pos: '1:43', rem: '-2:48', pct: '38%' };
export const likedArt = 'linear-gradient(135deg,#ff6a5c,#bf5af2)';
