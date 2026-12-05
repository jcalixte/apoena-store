#!/usr/bin/env bash
# Compiles ApoenaStore and assembles "build/Apoena Store.app".
#
# Signs with a Developer ID Application identity if the keychain holds one, and with the self-signed
# certificate from setup-signing.sh otherwise. STORE_IDENTITY overrides both.
set -euo pipefail

cd "$(dirname "$0")/.."

IDENTITY="${STORE_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
	found="$(security find-identity -v -p codesigning 2>/dev/null |
		sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p')"
	if [ "$(printf '%s' "$found" | grep -c . || true)" -gt 1 ]; then
		echo "! This keychain holds more than one Developer ID Application identity:" >&2
		echo "$found" | sed 's/^/    /' >&2
		echo "  Set STORE_IDENTITY to the one that signs Apoena Store." >&2
		exit 1
	fi
	IDENTITY="${found:-Apoena Store Self-Signed}"
fi

# Notarization needs a secure timestamp and the hardened runtime; a self-signed certificate can
# have neither.
case "$IDENTITY" in
"Developer ID Application:"*) SIGN_OPTIONS=(--options runtime --timestamp) ;;
*) SIGN_OPTIONS=(--timestamp=none) ;;
esac

APP="build/Apoena Store.app"
EXECUTABLE="ApoenaStore"
CONFIGURATION="${1:-release}"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' Resources/Info.plist)"

swift build -c "$CONFIGURATION"
BINARY="$(swift build -c "$CONFIGURATION" --show-bin-path)/$EXECUTABLE"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/$EXECUTABLE"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' >"$APP/Contents/PkgInfo"

if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
	codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "${SIGN_OPTIONS[@]}" "$APP"
	echo "✓ Signed with '$IDENTITY'."
else
	codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
	echo "! No '$IDENTITY' certificate found, so this build is signed ad-hoc."
	echo "  Run scripts/setup-signing.sh once for a stable signature."
fi

echo "→ $APP"
