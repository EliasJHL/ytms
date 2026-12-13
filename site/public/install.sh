#!/bin/sh
# Installs or updates ytms (https://ytms.kasvith.me):
#
#   curl -fsSL https://ytms.kasvith.me/install.sh | sh
#
# ytms isn't notarized, and a browser download gets macOS's quarantine flag, which makes Gatekeeper
# block the first launch. curl doesn't add that flag, so ytms installed this way just opens — no
# `xattr` step. Run it again to update. Set YTMS_DEST to install somewhere other than /Applications.
set -eu

repo=https://github.com/kasvith/ytms

fail() {
    printf 'ytms: %s\n' "$1" >&2
    exit 1
}

# Downloads $1 to $2. GitHub answers 404 for releases/latest until the first release is published.
download() {
    status=$(curl -sSL -o "$2" -w '%{http_code}' "$1") || fail "couldn't reach GitHub. Check your connection and try again."
    [ "$status" != 404 ] || fail "there's no ytms release to install yet. Watch $repo for the first one."
    [ "$status" = 200 ] || fail "the download failed (HTTP $status). Try again in a minute."
}

# Everything runs from main, called on the last line, so a half-downloaded script does nothing.
main() {
    [ "$(uname -s)" = Darwin ] || fail "ytms is a macOS app."

    # Standard (non-admin) accounts can't write to /Applications; use ~/Applications instead.
    dest=${YTMS_DEST:-/Applications}
    if [ -z "${YTMS_DEST:-}" ] && [ ! -w /Applications ]; then
        dest="$HOME/Applications"
    fi
    mkdir -p "$dest"
    [ -w "$dest" ] || fail "can't write to $dest."
    app="$dest/ytms.app"

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    # Each kind of Mac has its own app. By the hardware, not uname, so a Terminal under Rosetta still gets
    # Apple silicon's; that one keeps the name older versions update from.
    zip=ytms.zip
    [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || zip=ytms-intel.zip

    echo "Downloading ytms…"
    base=$repo/releases/latest/download
    download "$base/$zip" "$tmp/$zip"
    download "$base/$zip.sha256" "$tmp/$zip.sha256"
    (cd "$tmp" && shasum -a 256 -c "$zip.sha256" >/dev/null 2>&1) || fail "the download didn't match its checksum."
    ditto -x -k "$tmp/$zip" "$tmp/new"
    [ -d "$tmp/new/ytms.app" ] || fail "the download didn't contain ytms.app."

    # The app says which macOS it needs (LSMinimumSystemVersion), so this check follows each release.
    need=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$tmp/new/ytms.app/Contents/Info.plist" 2>/dev/null) || need=0
    [ "$(sw_vers -productVersion | cut -d. -f1)" -ge "${need%%.*}" ] || fail "this version of ytms needs macOS ${need%%.*} or later."

    # Quit only the copy being replaced. Anchored, so it matches that app's own process and nothing
    # that merely mentions its path.
    running="^$app/Contents/MacOS/ytms\$"
    if pgrep -f "$running" >/dev/null; then
        echo "Quitting ytms…"
        pkill -f "$running" || true
        i=0
        while pgrep -f "$running" >/dev/null && [ "$i" -lt 50 ]; do
            sleep 0.2
            i=$((i + 1))
        done
    fi

    # Swap: the old copy goes into the temp folder (removed on exit), restored if the move fails.
    [ -e "$app" ] && mv "$app" "$tmp/old.app"
    if ! mv "$tmp/new/ytms.app" "$app"; then
        [ -e "$tmp/old.app" ] && mv "$tmp/old.app" "$app"
        fail "couldn't move ytms.app into $dest."
    fi

    version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$app/Contents/Info.plist" 2>/dev/null || true)
    echo "Installed ytms ${version:+v$version }to $dest"
    open "$app"
}

main "$@"
