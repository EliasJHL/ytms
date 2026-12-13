#!/bin/bash
#
# Builds a release ytms.app bundle (Dock identity, bundle id com.kasvith.ytms) into dist/.
# Usage: scripts/package.sh [--debug] [--intel] [--open]
#   --debug  a debug build instead, dist/ytms-dev.app (com.kasvith.ytms.dev), with the dev harness MCP
#            server on 127.0.0.1:47811 (see .mcp.json)
#   --intel  the app for Intel Macs (x86_64) instead of Apple silicon; runs here under Rosetta. Releases
#            ship one app for each (release.yml), not one universal app twice the size.
#
set -euo pipefail
cd "$(dirname "$0")/.."

DIST="dist"

CONFIG=release
OPEN=false
ARCH=arm64          # the app's architecture
BUILD_ARCHS=""      # what swift build makes: a debug build only the app's (this Mac's, or --intel)
for arg in "$@"; do
    case "$arg" in
        --debug) CONFIG=debug ;;
        --open) OPEN=true ;;
        --intel) ARCH=x86_64; BUILD_ARCHS="--arch x86_64" ;;
        *) echo "unknown option $arg" >&2; exit 1 ;;
    esac
done
# A debug build is ytms-dev, an app of its own (below): its bundle, executable and name.
APP_NAME="ytms"
[ "$CONFIG" = debug ] && APP_NAME="ytms-dev"
APP="$DIST/$APP_NAME.app"

echo "▸ Building ${CONFIG}…"
# SwiftPM links through clang with --sysroot, which leaves clang without the SDK's version, so the binary
# records the deployment target (15.0) as its SDK and macOS 26 lays the window out as an old app's: the
# window's buttons above the toolbar's line. -isysroot gives clang the SDK, and the binary its version.
SDK="$(xcrun --sdk macosx --show-sdk-path)"
# A release builds both architectures at once: in parallel, in about the time of one (each module compiles
# as one job, leaving cores idle), and the app takes its own slice. So release.yml's second run, --intel,
# only assembles.
[ "$CONFIG" = release ] && BUILD_ARCHS="--arch arm64 --arch x86_64"
# shellcheck disable=SC2086   # BUILD_ARCHS is a list of flags, split on purpose
swift build -c "$CONFIG" $BUILD_ARCHS -Xswiftc -Xclang-linker -Xswiftc -isysroot -Xswiftc -Xclang-linker -Xswiftc "$SDK"
# shellcheck disable=SC2086
RELEASE_DIR="$(swift build -c "$CONFIG" $BUILD_ARCHS --show-bin-path)"
# A binary's $ARCH slice, from a universal binary or a single one. ditto --arch writes nothing, and still
# succeeds, when the binary hasn't got it: hence the check.
slice() { ditto --arch "$ARCH" "$1" "$2" && [ -f "$2" ] || { echo "$1 has no $ARCH" >&2; exit 1; }; }

echo "▸ Assembling $APP_NAME.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

slice "$RELEASE_DIR/ytms" "$APP/Contents/MacOS/$APP_NAME"
cp "Packaging/Info.plist"   "$APP/Contents/Info.plist"
# The icon: "Two into one", from its 1024 px master (the art keeps the macOS grid's transparent margin).
# ponytail: one look only; dark, clear and tinted need an Icon Composer .icon compiled by actool.
ICON="Assets/AppIcon/ytms-icon-1024.png"
if [ -f "$ICON" ]; then
    ICONSET="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$ICONSET"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$ICON" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
        sips -z $((size * 2)) $((size * 2)) "$ICON" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"

# SwiftPM resource bundles (YTMKit's challenge solver JS, etc.) go in Contents/Resources, the signed
# app-bundle resource area.
for bundle in "$RELEASE_DIR"/*.bundle; do
    [ -e "$bundle" ] || continue
    [[ "$bundle" == *Tests.bundle ]] && continue   # test fixtures, there when tests were built alongside
    cp -R "$bundle" "$APP/Contents/Resources/"
done
# The app looks for them there (ChallengeSolver.resources); without them it can't play.
[ -d "$APP/Contents/Resources/ytms_YTMKit.bundle" ] || { echo "YTMKit's resources are missing" >&2; exit 1; }

# The desktop widgets: an app extension, the ytmsWidgets binary with its own Info.plist and sandbox.
WIDGETS="$APP/Contents/PlugIns/ytmsWidgets.appex"
mkdir -p "$WIDGETS/Contents/MacOS" "$WIDGETS/Contents/Resources"
slice "$RELEASE_DIR/ytmsWidgets" "$WIDGETS/Contents/MacOS/ytmsWidgets"
cp "Packaging/Widgets-Info.plist" "$WIDGETS/Contents/Info.plist"

# The widgets' buttons are App Intents (Sources/WidgetShared, linked into both binaries). The system
# finds them through Metadata.appintents, which Xcode's build makes and SwiftPM's doesn't, so: compile
# WidgetShared once more for its compile-time values, run Xcode's extractor on them, and give both
# bundles the result. Without Xcode (Command Line Tools only) the widgets show, but their buttons do nothing.
if PROCESSOR="$(xcrun --find appintentsmetadataprocessor 2>/dev/null)"; then
    echo "▸ Extracting App Intents metadata…"
    META="$(mktemp -d)"
    # The protocols Xcode gathers values for (its SWIFT_EMIT_CONST_VALUE_PROTOCOLS).
    echo '["AppIntent", "EntityQuery", "AppEntity", "TransientEntity", "AppEnum", "AppShortcutProviding",
           "AppShortcutsProvider", "AnyResolverProviding", "AppIntentsPackage", "DynamicOptionsProvider",
           "_IntentValueRepresentable", "_AssistantIntentsProvider", "_GenerativeFunctionExtractable",
           "IntentValueQuery", "Resolver"]' > "$META/protocols.json"
    ls "$PWD"/Sources/WidgetShared/*.swift > "$META/sources"
    xcrun swiftc -emit-module -emit-module-path "$META/WidgetShared.swiftmodule" -wmo -parse-as-library \
        -swift-version 6 -module-name WidgetShared -target arm64-apple-macos15.0 \
        -emit-const-values-path "$META/WidgetShared.swiftconstvalues" \
        -Xfrontend -const-gather-protocols-file -Xfrontend "$META/protocols.json" Sources/WidgetShared/*.swift
    echo "$META/WidgetShared.swiftconstvalues" > "$META/constvalues"
    : > "$META/none"
    "$PROCESSOR" --toolchain-dir "$(dirname "$(dirname "$(dirname "$PROCESSOR")")")" \
        --module-name WidgetShared --sdk-root "$(xcrun --sdk macosx --show-sdk-path)" \
        --xcode-version "$(xcodebuild -version | awk '/Build version/ {print $3}')" \
        --platform-family macOS --deployment-target 15.0 --target-triple arm64-apple-macos15.0 \
        --source-file-list "$META/sources" --swift-const-vals-list "$META/constvalues" \
        --metadata-file-list "$META/none" --static-metadata-file-list "$META/none" \
        --compile-time-extraction --deployment-aware-processing --no-app-shortcuts-localization \
        --force --output "$META/out" 2>&1 | sed 's/^/    /'
    [ -d "$META/out/Metadata.appintents" ] || { echo "App Intents metadata is missing" >&2; exit 1; }
    cp -R "$META/out/Metadata.appintents" "$APP/Contents/Resources/"
    cp -R "$META/out/Metadata.appintents" "$WIDGETS/Contents/Resources/"
else
    echo "▸ No App Intents metadata (that needs Xcode): the widgets' buttons won't work." >&2
fi

# The release workflow passes the tag; local builds default to the latest tag so a dev build
# doesn't look outdated to the update checker. No reachable tag (a shallow CI checkout) → unstamped.
if [ -z "${VERSION:-}" ]; then
    VERSION="$(git describe --tags --abbrev=0 2>/dev/null || true)"
    VERSION="${VERSION#v}"
fi
if [ -n "${VERSION:-}" ]; then
    echo "▸ Stamping version ${VERSION}…"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$WIDGETS/Contents/Info.plist"
fi

# A debug build is an app of its own, ytms-dev. Under the released id it would be the installed ytms
# to macOS: the two would share, and fight over, the widgets, the notifications and the settings. Its
# widgets read Widgets Dev (WidgetSnapshot.folder), and its update checker is off (UpdateChecker).
ENTITLEMENTS=Packaging/Widgets.entitlements
if [ "$CONFIG" = debug ]; then
    echo "▸ Naming it ytms-dev (com.kasvith.ytms.dev)…"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.kasvith.ytms.dev" -c "Set :CFBundleExecutable ytms-dev" \
        -c "Set :CFBundleName ytms-dev" -c "Set :CFBundleDisplayName ytms-dev" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.kasvith.ytms.dev.widgets" \
        -c "Set :CFBundleDisplayName ytms-dev" "$WIDGETS/Contents/Info.plist"
    ENTITLEMENTS="$(mktemp)"
    sed 's|ytms/Widgets/|ytms/Widgets Dev/|' Packaging/Widgets.entitlements > "$ENTITLEMENTS"
fi

# The Keychain ties the saved session to the signing team: an Apple Development certificate (free
# with an Apple ID, made in Xcode › Settings › Accounts) keeps it the same app from build to build,
# so it stops asking after every rebuild. Without a team, it's tied to the exact build. Failing that,
# a self-signed "ytms Development" identity; then ad hoc (CI, a fresh Mac). YTMS_SIGN_IDENTITY overrides.
APPLE_DEV="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')"
IDENTITY="${YTMS_SIGN_IDENTITY:-${APPLE_DEV:-ytms Development}}"
if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    echo "▸ Code signing (${IDENTITY})…"
else
    echo "▸ Code signing (ad-hoc)…"
    IDENTITY=-
fi
# Inside out: the widget extension (sandboxed, as macOS requires of one) first, then the app that seals it.
codesign --force --sign "$IDENTITY" --entitlements "$ENTITLEMENTS" "$WIDGETS"
codesign --force --sign "$IDENTITY" "$APP"

echo "▸ Verifying signature…"
codesign --verify --strict "$APP"

echo "✓ Built $APP"
codesign -dv "$APP" 2>&1 | sed 's/^/    /' || true

if $OPEN; then
    echo "▸ Launching…"
    open "$APP"
fi
