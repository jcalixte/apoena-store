#!/usr/bin/env bash
# Signs with the Developer ID, notarizes, staples, and zips build/ApoenaStore-<version>.zip.
#
#   ./scripts/release.sh                 build, sign, submit, wait, staple
#   ./scripts/release.sh --staple-only   staple what is in build/, for a submission accepted after
#                                        the wait died. Never rebuild for that: a new signature is
#                                        not the one the ticket was issued for.
#
# Notary credentials come from the keychain profile $STORE_NOTARY_PROFILE, by default the one
# Starkit and Cran already use: the profile belongs to the Apple account, not to an app.
set -euo pipefail

cd "$(dirname "$0")/.."

STAPLE_ONLY=no
if [ "${1:-}" = "--staple-only" ]; then
	STAPLE_ONLY=yes
	shift
fi

PROFILE="${STORE_NOTARY_PROFILE:-starkit-notary}"
CONFIGURATION="${1:-release}"
APP="build/Apoena Store.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
ZIP="build/ApoenaStore-$VERSION.zip"

staple_and_verify() {
	xcrun stapler staple "$APP"
	rm -f "$ZIP"
	ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

	xcrun stapler validate "$APP"
	spctl -a -vvv --type exec "$APP"

	echo "→ $ZIP (notarized and stapled)"
}

if [ "$STAPLE_ONLY" = yes ]; then
	if [ ! -d "$APP" ]; then
		echo "! $APP is not there, so there is nothing to staple." >&2
		echo "  --staple-only finishes a submission that was accepted after the wait died; it" >&2
		echo "  cannot recover a build that has been deleted since." >&2
		exit 1
	fi
	staple_and_verify
	exit 0
fi

# Apple's own answer is printed, because "no such profile" and "an agreement is waiting at
# developer.apple.com" fail this same call and are fixed in different places.
if ! answer="$(xcrun notarytool history --keychain-profile "$PROFILE" 2>&1)"; then
	echo "! Notarization is not available under the profile '$PROFILE':" >&2
	echo "$answer" | sed 's/^/    /' >&2
	echo "  A missing profile is stored once, with an app-specific password from appleid.apple.com:" >&2
	echo "    xcrun notarytool store-credentials $PROFILE \\" >&2
	echo "      --apple-id <your Apple ID> --team-id <your Team ID> --password <app-specific>" >&2
	echo "  An agreement error is accepted at https://developer.apple.com/account." >&2
	exit 1
fi

./scripts/build.sh "$CONFIGURATION"

AUTHORITY="$(codesign -dvvv "$APP" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
case "$AUTHORITY" in
"Developer ID Application:"*) ;;
*)
	echo "! $APP is signed by '${AUTHORITY:-nothing that names an authority}', which" >&2
	echo "  notarization will not accept. A Developer ID Application certificate has to be in" >&2
	echo "  the keychain — see build.sh." >&2
	exit 1
	;;
esac

rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

if ! xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait; then
	echo "! Notarization was refused, or the wait ended before Apple answered." >&2
	echo "  Which one it was, and why, from the submission id printed above:" >&2
	echo "    xcrun notarytool info <submission-id> --keychain-profile $PROFILE" >&2
	echo "    xcrun notarytool log  <submission-id> --keychain-profile $PROFILE" >&2
	echo "  If it says Accepted, finish without rebuilding:" >&2
	echo "    ./scripts/release.sh --staple-only" >&2
	exit 1
fi

staple_and_verify
