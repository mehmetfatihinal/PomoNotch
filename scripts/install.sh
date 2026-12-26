#!/usr/bin/env bash
set -euo pipefail

REPO="mehmetfatihinal/PomoNotch"
APP_DST="/Applications/PomoNotch.app"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Error: PomoNotch requires macOS 26 (Tahoe) or later." >&2
    exit 1
fi

MACOS_MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
if [ "${MACOS_MAJOR:-0}" -lt 26 ]; then
    echo "Warning: PomoNotch is built for macOS 26 (Tahoe)+ (detected $(sw_vers -productVersion))." >&2
fi

TMP_DIR="$(mktemp -d /tmp/pomonotch-install.XXXXXX)"
MOUNT_DIR="$TMP_DIR/mnt"
DMG_FILE="$TMP_DIR/PomoNotch.dmg"

cleanup() {
    if [ -d "$MOUNT_DIR" ]; then
        hdiutil detach "$MOUNT_DIR" -quiet 2>/dev/null || true
    fi
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "==> Fetching latest release metadata from github.com/$REPO..."
DMG_URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | python3 -c '
import json, sys
data = json.load(sys.stdin)
for a in data.get("assets", []):
    if a.get("name", "").endswith(".dmg"):
        print(a["browser_download_url"])
        break
')"

if [ -z "$DMG_URL" ]; then
    echo "Error: Could not find a .dmg asset in the latest GitHub release." >&2
    exit 1
fi

echo "==> Downloading $DMG_URL..."
curl -fL "$DMG_URL" -o "$DMG_FILE"

echo "==> Mounting DMG..."
mkdir -p "$MOUNT_DIR"
hdiutil attach "$DMG_FILE" -mountpoint "$MOUNT_DIR" -nobrowse -quiet

echo "==> Installing to $APP_DST..."
pkill -x PomoNotch 2>/dev/null || true
sleep 0.4
rm -rf "$APP_DST"
ditto "$MOUNT_DIR/PomoNotch.app" "$APP_DST"
xattr -dr com.apple.quarantine "$APP_DST" 2>/dev/null || true

echo "==> Launching PomoNotch..."
open "$APP_DST"
echo "Done! PomoNotch is installed and running."
