#!/bin/bash
# Builds Homelab Widget on this Mac, installs it and starts it at login.
#
#   ./install.sh USER@HOST     install, update or change the server
#   ./install.sh --uninstall   remove everything this script added
set -euo pipefail
cd "$(dirname "$0")"

ID=local.homelab-widget
APP="$HOME/Applications/Homelab Widget.app"
AGENT="$HOME/Library/LaunchAgents/$ID.plist"

fail() { echo "error: $1" >&2; exit 1; }
stop() { launchctl bootout "gui/$UID/$ID" 2>/dev/null || true; }

if [[ "${1:-}" == --uninstall ]]; then
    stop
    rm -rf "$APP" "$AGENT"
    defaults delete "$ID" 2>/dev/null || true
    echo "Homelab Widget was removed."
    exit
fi

HOST="${1:-}"
[[ -n "$HOST" && "$HOST" != -* ]] || fail "usage: ./install.sh USER@HOST"

SDK=$(xcrun --sdk macosx --show-sdk-version 2>/dev/null) || fail "install Apple's compiler first: xcode-select --install"
(( ${SDK%%.*} >= 26 )) || fail "the compiler is too old (macOS $SDK SDK). Update the Command Line Tools in System Settings > General > Software Update"

echo "Checking the server..."
ssh -o BatchMode=yes -o ConnectTimeout=10 -- "$HOST" true \
    || fail "couldn't sign in to $HOST without a password"
ssh -o BatchMode=yes -- "$HOST" test -r /run/homelab-stats/report.json \
    || fail "the collector isn't running on $HOST. Install it first, as the README explains"

echo "Building..."
BUILD=$(mktemp -d)
trap 'rm -rf "$BUILD"' EXIT
NEW="$BUILD/Homelab Widget.app"
mkdir -p "$NEW/Contents/MacOS"
xcrun --sdk macosx swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos26.0" \
    Sources/*.swift -o "$NEW/Contents/MacOS/HomelabWidget"
cat > "$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleIdentifier</key><string>$ID</string>
    <key>CFBundleName</key><string>Homelab Widget</string>
    <key>CFBundleExecutable</key><string>HomelabWidget</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.2</string>
    <key>LSMinimumSystemVersion</key><string>26.0</string>
    <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$NEW"

echo "Installing..."
stop
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
rm -rf "$APP"
mv "$NEW" "$APP"
defaults write "$ID" host -string "$HOST"
cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>Label</key><string>$ID</string>
    <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/HomelabWidget</string></array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
</dict></plist>
PLIST
# launchd can take a moment to let go of the version that was just stopped.
for _ in 1 2 3 4 5; do
    launchctl bootstrap "gui/$UID" "$AGENT" 2>/dev/null && { echo "Done. The widget is on your desktop."; exit; }
    sleep 1
done
fail "macOS didn't start the widget. Open it from ~/Applications instead."
