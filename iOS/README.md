# ytms for iPhone

The iPhone app, built on the Mac app's code: YTMKit (the YouTube Music protocol, streams, the challenge
solver) as a package product, and from `Sources/ytms` the player, account, downloads, database and lyrics,
compiled straight into the app. Only the screens in `iOS/Sources` are the iPhone's own. iOS 26.

```bash
cd iOS
xcodegen generate              # makes ytms-iOS.xcodeproj from project.yml (not committed)
open ytms-iOS.xcodeproj        # or build for a simulator:
xcodebuild -project ytms-iOS.xcodeproj -scheme ytmsiOS -destination 'platform=iOS Simulator,name=iPhone 17' build
./testflight.sh                # archive and upload to App Store Connect; the build number is the commit count
```

A file shared with the Mac that needs an iOS difference gets `#if os(macOS)` in place (NowPlaying.swift's
artwork, OutputBuffer, Downloads' folder, SignInView's size). A Mac-only type a shared file reads gets a small
stand-in here (WindowChrome.swift, DevLog.swift).

Debug builds take launch arguments to open a screen in the simulator: `-ytmsPlay <search>`, `-ytmsTab
library`, `-ytmsOpen artist:UC…`, `-ytmsSearch <text>`, `-ytmsNowPlaying YES -ytmsPanel lyrics`.
