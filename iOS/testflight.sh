#!/bin/zsh
# Archives the iPhone app and uploads it to App Store Connect, for TestFlight. The build number is the
# commit count, so each upload from a new commit is a new build. Signing and the upload go through the
# Apple ID signed in to Xcode (Settings › Accounts).
set -euo pipefail
cd "$(dirname "$0")"

BUILD=$(git rev-list --count HEAD)
xcodegen generate -q
rm -rf build/ytms.xcarchive build/export
xcodebuild -project ytms-iOS.xcodeproj -scheme ytmsiOS -configuration Release -destination 'generic/platform=iOS' \
    -archivePath build/ytms.xcarchive -allowProvisioningUpdates CURRENT_PROJECT_VERSION="$BUILD" -quiet archive
xcodebuild -exportArchive -archivePath build/ytms.xcarchive -exportPath build/export \
    -exportOptionsPlist ExportOptions.plist -allowProvisioningUpdates
echo "Uploaded build $BUILD. TestFlight shows it once App Store Connect has processed it (5–15 min)."
