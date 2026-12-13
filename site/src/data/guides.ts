import { anonymousStreams, minMacOS, site } from './site';
// The how-to guides (src/pages/guides/[guide].astro), and the same text for /llms-full.txt. Each one answers
// a question people search for, straight answer first, then the honest options, then ytms. Every claim about
// Google's or anyone else's app is checked against their own docs (support.google.com/youtubemusic,
// support.apple.com, the project's repository); leave out anything that can't be confirmed, and update
// `modified` when a page changes.

export interface GuideSection {
  heading: string;
  body?: string[];
  steps?: string[];
  /** Where the section's claims come from, shown as a small link after it. */
  source?: { href: string; label: string };
}

export interface Guide {
  slug: string;
  title: string;
  description: string;
  h1: string;
  /** Its link in the site footer's Guides column. */
  nav: string;
  /** The short answer at the top: the one paragraph a searcher needs. */
  answer: string;
  published: string;
  modified: string;
  sections: GuideSection[];
  /** An optional comparison table: a header row, then rows of cells (the last column is ytms). */
  table?: { heading: string; head: string[]; rows: string[][] };
  /** The closing pitch for ytms, with one of the landing page's replicas beside it. */
  ytms: { heading: string; body: string[]; show: 'window' | 'crossfade' | 'menubar' | 'widgets' };
  faqs: { q: string; a: string }[];
  /** Comparison pages (by slug) that link back to this guide. */
  compare: string[];
}

export const guidePath = (g: Guide) => `/guides/${g.slug}/`;

export const guides: Guide[] = [
  {
    slug: 'youtube-music-app-for-mac',
    title: 'Is there a YouTube Music app for Mac? | ytms',
    description:
      'Google doesn’t make a YouTube Music app for Mac. Here’s how to install the website as a web app with Chrome or Safari, what it can’t do, and a free native Mac app.',
    h1: 'Is there a YouTube Music app for Mac?',
    nav: 'YouTube Music app for Mac',
    answer:
      'Not from Google. On a computer, YouTube Music is a website: Google supports it in Chrome, Firefox, Safari and Edge, and lets Chrome install it as a web app. Safari can add it to the Dock too. For a real Mac app, ytms is a free, open-source YouTube Music app written in Swift.',
    published: '2026-12-07',
    modified: '2026-12-07',
    sections: [
      {
        heading: 'Install YouTube Music as a web app with Chrome',
        body: ['Google’s own way to get YouTube Music out of a browser tab is Chrome’s installable web app. It opens in its own window with its own Dock icon, but it’s still the website inside.'],
        steps: [
          'Open music.youtube.com in Chrome.',
          'Click the More menu (⋮) at the top right.',
          'Choose Cast, Save, and Share, then Install YouTube Music.',
          'Click Install.',
        ],
        source: { href: 'https://support.google.com/youtubemusic/answer/9231765?hl=en&co=GENIE.Platform%3DDesktop', label: 'YouTube Music Help: install the web app' },
      },
      {
        heading: 'Add YouTube Music to the Dock with Safari',
        body: [
          'On macOS Sonoma 14 or later, Safari can turn any website into a web app. The web app keeps its own cookies, apart from Safari’s, so you sign in to YouTube Music again inside it.',
        ],
        steps: [
          'Open music.youtube.com in Safari.',
          'Choose File › Add to Dock, or click the Share button and choose Add to Dock.',
          'Keep the name, or type a new one, then click Add.',
        ],
        source: { href: 'https://support.apple.com/en-us/104996', label: 'Apple Support: use Safari web apps on Mac' },
      },
      {
        heading: 'What a web app can’t do',
        body: [
          'A web app is the same website in a window of its own, so it does what the website does and no more. YouTube Music’s downloads are for its phone and tablet apps: on a computer, Google’s help still sends you to your mobile device. And YouTube Music has no crossfade setting of its own, on the web or elsewhere.',
          'It also stays a web page: no menu bar player, no Dock menu, and a design that’s the same on every computer rather than at home on a Mac.',
        ],
        source: { href: 'https://support.google.com/youtubemusic/answer/6313535?hl=en&co=GENIE.Platform%3DDesktop', label: 'YouTube Music Help: download music' },
      },
    ],
    table: {
      heading: 'The website, the web app and ytms',
      head: ['', 'In a browser', 'As a web app', 'ytms'],
      rows: [
        ['What it is', 'The music.youtube.com website', 'The same website in its own window', 'A native Mac app, written in Swift'],
        ['Own window and Dock icon', 'No, a tab', 'Yes', 'Yes'],
        ['Offline downloads', 'No', 'No', 'Songs, albums and playlists'],
        ['Crossfade', 'No', 'No', '1 to 12 seconds, three curves'],
        ['Menu bar player', 'No', 'No', 'Yes, with Up Next and a sleep timer'],
        ['Price', 'Free with ads, or Premium', 'Free with ads, or Premium', anonymousStreams ? 'Free and open source' : 'Free and open source; Premium streams at 256 kbps'],
      ],
    },
    ytms: {
      heading: 'Or use a real Mac app',
      body: [
        'ytms is a YouTube Music app built for macOS with SwiftUI: Liquid Glass, a player in the toolbar like Apple’s Music, crossfade, gapless albums, synced lyrics, offline downloads, and a menu bar player. It signs in to your own YouTube Music account and talks to YouTube Music directly.',
        `It’s free, open source, and needs macOS ${minMacOS} or later, on Apple silicon or Intel.`,
      ],
      show: 'window',
    },
    faqs: [
      { q: 'Does Google make a YouTube Music app for Mac?', a: 'No. Google’s help covers YouTube Music in a web browser and as a web app installed from Chrome. There’s no Mac app from Google.' },
      { q: 'Is ytms an official YouTube Music app?', a: 'No. ytms is an independent, unofficial app. YouTube Music is a trademark of Google LLC.' },
      { q: 'Can I download YouTube Music songs on a Mac?', a: 'Not with Google’s own apps: their downloads are for phones and tablets. ytms can download songs, albums and playlists to play offline on your Mac.' },
      { q: 'Does the Safari web app share my sign-in with Safari?', a: 'No. Apple’s web apps keep their own cookies and website data, so you sign in to YouTube Music again inside the web app.' },
    ],
    compare: ['youtube-music-web', 'kaset', 'pear-desktop', 'ytmdesktop'],
  },
  {
    slug: 'youtube-music-crossfade',
    title: 'Does YouTube Music have crossfade? How to crossfade on Mac | ytms',
    description:
      'YouTube Music has no official crossfade setting. Here’s how to crossfade YouTube Music on a Mac with ytms: 1 to 12 seconds, three curves, gapless albums kept intact.',
    h1: 'Does YouTube Music have crossfade?',
    nav: 'Crossfade in YouTube Music',
    answer:
      'No official one: Google’s YouTube Music help describes no crossfade setting, on the web, Android or iPhone. On a Mac, ytms crossfades every song into the next, over 1 to 12 seconds, with a choice of three fade curves, and keeps albums gapless.',
    published: '2026-12-07',
    modified: '2026-12-07',
    sections: [
      {
        heading: 'What crossfade does',
        body: [
          'Without crossfade, one song ends, there’s a beat of silence, and the next one starts. With it, the next song starts while the last one is still fading out, so the music never stops. Apple Music and Spotify both have it; YouTube Music doesn’t.',
          'Some albums shouldn’t be crossfaded: a live record or a concept album where one track runs into the next. A good crossfade leaves those alone.',
        ],
      },
      {
        heading: 'Crossfade YouTube Music on a Mac with ytms',
        steps: [
          'Install ytms (one line in Terminal, below) and sign in to your YouTube Music account.',
          'Open Settings › Playback.',
          'Turn on Crossfade between songs, and drag Length to anything from 1 to 12 seconds.',
          'Pick a Curve: Equal power, Linear or S-curve.',
          'Leave Albums in order play gapless on, so albums aren’t crossfaded, and Quick fade when you skip on, so Next and Previous fade over 0.8 seconds instead of cutting.',
        ],
        body: ['You can also switch crossfade on and off from ytms in the menu bar, or from its Dock menu.'],
      },
      {
        heading: 'Which curve to pick',
        body: [
          'Equal power, the default, keeps the sound just as full all the way through the fade, so there’s no dip in the middle. Linear turns one song down as the other comes up in a straight line, which dips a little halfway. S-curve holds each song longer and swaps them quickly in the middle, which suits songs with strong endings.',
          'Match loudness, in Settings › Sound, plays every song at the same perceived volume, so a quiet song doesn’t fade into a loud one.',
        ],
      },
      {
        heading: 'On Windows or Linux',
        body: [
          'ytms is Mac only. Pear Desktop, an open-source YouTube Music app for Windows, macOS and Linux built on Electron, has a Crossfade plugin, marked beta.',
        ],
        source: { href: 'https://github.com/pear-devs/pear-desktop', label: 'Pear Desktop on GitHub' },
      },
    ],
    ytms: {
      heading: 'Crossfade, the way you like it',
      body: [
        'ytms is a free, open-source YouTube Music app for the Mac. Crossfade is on from the start, at 6 seconds with Equal power, and every setting is a click away in Settings › Playback.',
      ],
      show: 'crossfade',
    },
    faqs: [
      { q: 'Does YouTube Music have crossfade on Android or iPhone?', a: 'Google’s YouTube Music help doesn’t describe a crossfade setting on any platform. Reports in December 2026 of an unreleased crossfade setting in the Android app haven’t been confirmed by Google.' },
      { q: 'Does ytms crossfade between songs on the same album?', a: 'Not by default: songs from the same album, played in order, run straight into each other with no fade. Turn off Albums in order play gapless in Settings › Playback to crossfade them too.' },
      { q: 'Does crossfade work over AirPlay?', a: 'Over AirPlay, ytms changes songs with a clean cut instead of a fade.' },
      { q: 'Do I need YouTube Music Premium for crossfade in ytms?', a: anonymousStreams ? 'No. Crossfade works with any account.' : 'No. Crossfade works with any account. Premium streams at 256 kbps instead of 128.' },
    ],
    compare: ['youtube-music-web', 'pear-desktop', 'kaset'],
  },
  {
    slug: 'youtube-music-menu-bar-mac',
    title: 'YouTube Music in the Mac menu bar and a mini player | ytms',
    description:
      'Put YouTube Music in your Mac’s menu bar, with the song, controls, Up Next, crossfade and a sleep timer, plus a floating mini player and Dock menu, using the free ytms app.',
    h1: 'YouTube Music in the Mac menu bar',
    nav: 'YouTube Music in the menu bar',
    answer:
      'YouTube Music on a computer is a website, so it has no menu bar icon of its own. ytms, a free YouTube Music app for Mac, puts a player in the menu bar: the song, its controls, the next three songs, crossfade and a sleep timer. It also has a floating mini player (⌥⌘M) and a Dock menu.',
    published: '2026-12-07',
    modified: '2026-12-07',
    sections: [
      {
        heading: 'Turn on the menu bar player',
        steps: [
          'Install ytms and sign in to your YouTube Music account.',
          'Open Settings › General.',
          'Turn on Show ytms in the menu bar. It’s on from the start.',
          'To see the song’s title next to the icon, turn on Show the song’s title next to it.',
        ],
        body: ['Click the icon to see what’s playing, like it, play, pause and skip, seek, see the next three songs, switch crossfade, or set a sleep timer. ⌘0 brings back the main window.'],
      },
      {
        heading: 'A mini player that floats above your work',
        body: [
          'Choose Window › Switch to Mini Player, press ⌥⌘M, or click the mini player button beside Up Next. It takes the main window’s place and stays above other windows and on every Space; Open ytms brings the window back.',
          'Its ⋯ button, or a right-click, picks its shape: the album cover alone, the cover with Up Next or the lyrics under it, or a strip for a corner of the screen. The same menu turns Keep on Top and Show on All Spaces off. If it’s open when you quit, ytms opens as the mini player next time.',
        ],
      },
      {
        heading: 'Control it from the Dock and the keyboard',
        body: [
          'Control-click ytms in the Dock to play or pause, skip, go back, like the song, start a radio from it, or switch crossfade. Your keyboard’s media keys, AirPods and Control Center work too, and inside the app Space plays and pauses, ⌘→ and ⌘← skip, and ⇧⌘N opens Now Playing.',
        ],
      },
    ],
    ytms: {
      heading: 'A player that’s always a click away',
      body: ['ytms is a free, open-source YouTube Music app for the Mac, written in Swift, that plugs into macOS the way Apple’s Music does.'],
      show: 'menubar',
    },
    faqs: [
      { q: 'Can I hide the menu bar icon?', a: 'Yes. Turn off Show ytms in the menu bar in Settings › General.' },
      { q: 'Does it work with my keyboard’s media keys?', a: 'Yes. ytms uses the same Now Playing controls as Apple’s apps, so media keys, AirPods and Control Center play, pause and skip.' },
    ],
    compare: ['youtube-music-web'],
  },
  {
    slug: 'download-youtube-music-mac',
    title: 'How to download YouTube Music on a Mac and listen offline | ytms',
    description:
      'Google has no YouTube Music app for Mac to download, and its offline downloads are for phones. Here’s how to install a free Mac app and download songs, albums and playlists.',
    h1: 'How to download YouTube Music on a Mac',
    nav: 'Download YouTube Music',
    answer:
      'Google has no YouTube Music app for Mac: on a computer it’s a website, and its downloads for offline listening are only in the phone and tablet apps. ytms is a free, open-source YouTube Music app for Mac. It installs with one line in Terminal and downloads songs, albums and playlists to play with no connection.',
    published: '2026-12-11',
    modified: '2026-12-11',
    sections: [
      {
        heading: 'What Google offers on a Mac',
        body: [
          'On a computer, YouTube Music is the music.youtube.com website, which Chrome can install as a web app. There’s no app to download from Google, and the website can’t keep music to play offline: Google’s help sends you to the YouTube Music app on a phone or tablet for that.',
        ],
        source: { href: 'https://support.google.com/youtubemusic/answer/6313535?hl=en&co=GENIE.Platform%3DDesktop', label: 'YouTube Music Help: download music' },
      },
      {
        heading: 'Install ytms',
        steps: [
          'Open Terminal, in Applications › Utilities.',
          `Paste ${site.install} and press Return. ytms installs to Applications and opens.`,
          'Click Sign In… and sign in to your YouTube Music account on Google’s own page.',
        ],
        body: [
          `ytms needs macOS ${minMacOS} or later, on a Mac with Apple silicon or Intel. The quickest way in is one line in Terminal. Or download the .dmg for your Mac from GitHub Releases, drag ytms to Applications, then run xattr -c /Applications/ytms.app once in Terminal, because ytms isn’t notarized.`,
        ],
      },
      {
        heading: 'Download songs, albums and playlists',
        steps: [
          'Right-click a song, or open its ⋯ menu, and choose Download. Choose several songs first, as in Finder, to download them all at once.',
          'On an album or a playlist, open the ⋯ menu at the top of the page and choose Download.',
          'Downloads, in the sidebar, lists everything you’ve downloaded, with its progress and size. Downloaded songs play with no connection.',
        ],
      },
      {
        heading: 'Where the files go',
        body: [
          'Each song is saved as an .m4a file: YouTube’s own AAC audio at 128 kbps, not re-encoded, with its title, artist, album, cover and lyrics. The files go in a ytms folder inside your Music folder, sorted by artist and album; Settings › Downloads picks another folder.',
          'A downloaded playlist keeps itself up to date: songs added to it later download too. Remove Download sends the files to the Trash rather than deleting them.',
        ],
      },
    ],
    ytms: {
      heading: 'Your music, on your Mac',
      body: [
        `ytms is a free, open-source YouTube Music app for the Mac, written in Swift. Besides downloads, it crossfades between songs, keeps albums gapless, shows synced lyrics and puts a player in the menu bar. It needs macOS ${minMacOS} or later, on Apple silicon or Intel.`,
      ],
      show: 'window',
    },
    faqs: [
      { q: 'Is there an official YouTube Music download for Mac?', a: 'No. Google offers YouTube Music on computers as a website, which Chrome can install as a web app. ytms is an unofficial app, installed from its GitHub releases.' },
      { q: 'Where does ytms save downloads?', a: 'In a ytms folder inside your Music folder, in folders by artist and album, unless you choose another folder in Settings › Downloads.' },
      { q: 'How much space do downloads take?', a: 'About 1 MB for each minute of music, since songs are saved as AAC at 128 kbps: a four-minute song is about 4 MB. The Downloads page shows how much each album and playlist takes.' },
      { q: 'Do downloaded playlists update?', a: 'Yes. Songs added to a downloaded playlist later download too. Turn off Keep downloaded playlists up to date in Settings › Downloads to stop that.' },
    ],
    compare: ['youtube-music-web', 'kaset', 'ytmdesktop'],
  },
  {
    slug: 'is-youtube-music-desktop-app-safe',
    title: 'Is a YouTube Music desktop app safe? What to check | ytms',
    description:
      'Google makes no YouTube Music desktop app, so every one you can install is unofficial. Here’s what to check before you sign in, and how ytms handles your Google account.',
    h1: 'Is a YouTube Music desktop app safe?',
    nav: 'Is a desktop app safe?',
    answer:
      'Google doesn’t make one, so every YouTube Music desktop app is unofficial, and how safe it is depends on the app. Pick one that’s open source, signs you in on Google’s own page, keeps your session on your computer, and comes from its own project’s releases. ytms, a free YouTube Music app for Mac, does all four.',
    published: '2026-12-11',
    modified: '2026-12-11',
    sections: [
      {
        heading: 'Every YouTube Music desktop app is unofficial',
        body: [
          'On computers, Google offers YouTube Music as a website, which Chrome can install as a web app. The desktop apps, such as ytms, Kaset, YouTube Music Desktop App (ytmdesktop), Pear Desktop and ytm-rs, are made by independent developers. Google doesn’t review or endorse them, and a change on YouTube Music’s side can stop one working until its developers fix it.',
        ],
        source: { href: 'https://support.google.com/youtubemusic/answer/9231765?hl=en&co=GENIE.Platform%3DDesktop', label: 'YouTube Music Help: install the web app' },
      },
      {
        heading: 'What to check before you sign in',
        steps: [
          'Is the code open? With open source, anyone can read what the app does with your account, and build it from the code themselves.',
          'Does it send you to Google’s own sign-in page? An app should never ask for your Google password in a form of its own.',
          'Where does your session go? It should stay on your computer, not pass through the developer’s server.',
          'Where does the download come from? Get the app from its project’s own site or GitHub releases, not a mirror or a “free download” site, which can bundle other software.',
          'Is it still updated? YouTube Music changes often, and an app nobody maintains stops working, or stops getting fixes.',
        ],
      },
      {
        heading: 'How ytms handles your account',
        body: [
          'You sign in on Google’s own page, in a private window inside ytms that keeps nothing once it closes. ytms then keeps the session YouTube Music gives it, never your password, in your Mac’s Keychain, for this Mac only, and sends it to YouTube Music and nowhere else. Sign Out… in Settings › Accounts deletes it.',
          'ytms has no server and no analytics. It talks to YouTube Music directly; to GitHub, to check for updates; and, for songs YouTube Music has no synced lyrics for, to LRCLib, an open lyrics database, with the song’s title, artist, album and length. Discord status is off until you turn it on, and then talks only to the Discord app on your Mac.',
        ],
        source: { href: 'https://github.com/kasvith/ytms/tree/main/Sources/ytms/Account', label: 'ytms’s sign-in code on GitHub' },
      },
      {
        heading: 'Why macOS can block it at first',
        body: [
          'ytms isn’t notarized by Apple, so macOS blocks a copy downloaded in a browser until you clear its quarantine flag with xattr -c. The Terminal install doesn’t meet that block, because curl doesn’t add the flag, and it checks the download against its published SHA-256 checksum before installing. Updates are checked the same way, and their code signature verified, before they replace the app.',
        ],
      },
    ],
    ytms: {
      heading: 'Open source, and your account stays on your Mac',
      body: [
        'ytms is a free, open-source YouTube Music app for the Mac, written in Swift. Every line is on GitHub under the MIT license, so you can read it, or build it yourself.',
      ],
      show: 'window',
    },
    faqs: [
      { q: 'Is ytms safe to use?', a: 'ytms is open source, signs you in on Google’s own page, keeps your session in your Mac’s Keychain, and has no server or analytics of its own. It’s also unofficial: Google doesn’t review or endorse it, so use it at your own discretion.' },
      { q: 'Does ytms see my Google password?', a: 'No. You type it into Google’s own sign-in page. ytms keeps only the session YouTube Music gives it once you’re signed in.' },
      { q: 'Is YouTube Music Desktop App (ytmdesktop) safe?', a: 'It’s open source under GPL-3.0, so its code can be read, and it loads the YouTube Music website itself, so you sign in on Google’s own page. Its release notes say the Mac version isn’t signed or notarized. Get it from its GitHub releases.' },
      { q: 'Does ytms track what I listen to?', a: anonymousStreams ? 'No. ytms has no analytics. Songs stream anonymously, and what you play goes into your own YouTube Music history, as it would on the website.' : 'No. ytms has no analytics, and talks to YouTube Music directly.' },
    ],
    compare: ['youtube-music-web', 'kaset', 'ytmdesktop', 'pear-desktop'],
  },
  {
    slug: 'youtube-music-discord-status',
    title: 'Show YouTube Music on Discord from a Mac | ytms',
    description:
      'YouTube Music doesn’t show on your Discord profile by itself. Here’s how to show the song you’re playing on Discord from a Mac, with the free ytms app.',
    h1: 'Show what you’re playing on YouTube Music in Discord',
    nav: 'YouTube Music on Discord',
    answer:
      'Not by itself: Discord’s help describes no YouTube Music connection, the way it has one for Spotify. On a Mac, ytms, a free YouTube Music app, shows the song on your Discord profile: its title, artist, cover and progress, with a Listen on YouTube Music button.',
    published: '2026-12-11',
    modified: '2026-12-11',
    sections: [
      {
        heading: 'Turn on Discord status in ytms',
        steps: [
          'Install ytms and sign in to your YouTube Music account.',
          'Open Settings › General.',
          'Turn on Show what you’re playing on Discord.',
          'Keep the Discord app open on the same Mac. ytms talks to it directly, so Discord in a web browser won’t show it.',
        ],
      },
      {
        heading: 'What your friends see',
        body: [
          'In the member list, you’re Listening to the song’s title. Your profile shows the title, the artist, the album’s cover, a bar with how far into the song you are, and a Listen on YouTube Music button that opens the song.',
          'Pause, and the status clears; play again and it’s back. ytms sends Discord only what’s playing, nothing about your account.',
        ],
        source: { href: 'https://support.discord.com/hc/en-us/articles/32330173689623', label: 'Discord: connections FAQ' },
      },
      {
        heading: 'On Windows or Linux',
        body: [
          'ytms is Mac only. Two open-source YouTube Music apps built on Electron show your Discord status on Windows, macOS and Linux: YouTube Music Desktop App (ytmdesktop), and Pear Desktop with its Discord Rich Presence plugin.',
        ],
        source: { href: 'https://github.com/ytmdesktop/ytmdesktop', label: 'YouTube Music Desktop App on GitHub' },
      },
    ],
    ytms: {
      heading: 'Your music, on your profile',
      body: [
        `ytms is a free, open-source YouTube Music app for the Mac, written in Swift. Discord status is one switch in Settings › General, off until you turn it on. It needs macOS ${minMacOS} or later, on Apple silicon or Intel.`,
      ],
      show: 'window',
    },
    faqs: [
      { q: 'Does it work with Discord in a browser?', a: 'No. ytms talks to the Discord app on the same Mac, so keep it open.' },
      { q: 'Does Discord show the song while it’s paused?', a: 'No. ytms clears your status when you pause, and sets it again when you play.' },
      { q: 'How do I turn it off?', a: 'Turn off Show what you’re playing on Discord in Settings › General, and your Discord status clears.' },
    ],
    compare: ['ytmdesktop', 'pear-desktop'],
  },
  {
    slug: 'youtube-music-widget-mac',
    title: 'A YouTube Music widget for your Mac desktop | ytms',
    description:
      'YouTube Music has no widget for the Mac. Here’s how to put a Now Playing widget on your desktop or in Notification Center, in three sizes, with the free ytms app.',
    h1: 'A YouTube Music widget for your Mac desktop',
    nav: 'YouTube Music widget',
    answer:
      'YouTube Music on a Mac is a website, so it has no widget. ytms, a free YouTube Music app for Mac, adds a Now Playing widget for the desktop and Notification Center, in three sizes: the cover and play/pause, then a progress bar with previous and next, then Like and the next four songs in Up Next.',
    published: '2026-12-11',
    modified: '2026-12-11',
    sections: [
      {
        heading: 'Add the widget to your desktop',
        steps: [
          'Install ytms, sign in and play something.',
          'Control-click the wallpaper and choose Edit Widgets.',
          'Search the widget gallery for ytms, and pick Small, Medium or Large.',
          'Click the widget to place it, or drag it anywhere on the desktop, then click Done.',
        ],
        body: ['It goes on the desktop, or in Notification Center: click the date and time in the menu bar, then Edit Widgets at the bottom. For the desktop:'],
        source: { href: 'https://support.apple.com/guide/mac-help/use-widgets-on-mac-mchl52be5da5/mac', label: 'Apple Support: add and customize widgets on Mac' },
      },
      {
        heading: 'What each size shows',
        body: [
          'Small shows the album cover, the song and play/pause. Medium adds a moving progress bar, with previous and next. Large adds Like and the next four songs in Up Next: click one to play it.',
          'The widget keeps up with every song change, and its buttons control ytms directly. It shows nothing about your account. To change its size later, Control-click it and choose another.',
        ],
      },
    ],
    ytms: {
      heading: 'Now Playing, right on your desktop',
      body: [
        `ytms is a free, open-source YouTube Music app for the Mac, written in Swift, with a menu bar player, a mini player and desktop widgets. It needs macOS ${minMacOS} or later, on Apple silicon or Intel.`,
      ],
      show: 'widgets',
    },
    faqs: [
      { q: 'Is there an official YouTube Music widget for Mac?', a: 'No. Google offers YouTube Music on computers as a website, which has no widget. ytms is an unofficial app with a Now Playing widget.' },
      { q: 'Can I control playback from the widget?', a: 'Yes. Every size has play/pause; Medium and Large add previous and next, and Large adds Like and the next four songs in Up Next.' },
      { q: 'Can I put it in Notification Center?', a: 'Yes. Click the date and time in the menu bar, then Edit Widgets at the bottom of Notification Center, and add ytms.' },
    ],
    compare: ['youtube-music-web'],
  },
];
