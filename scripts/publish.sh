#!/usr/bin/env bash
# Release, tag, GitHub Release, cask bump in the tap ($STORE_TAP, default ../homebrew-tap).
#
#   ./scripts/publish.sh 0.1.0 [notes.md]               everything
#   ./scripts/publish.sh --ship-only 0.1.0 [notes.md]   everything after the zip
#
# Bumps CFBundleShortVersionString (and CFBundleVersion by one) in Info.plist, commits and pushes
# it when it is not already <version>. --ship-only only checks it: the zip is already built.
# Notes default to the feat/fix/perf/refactor subjects since the last tag. The cask's sha256 is
# taken from what GitHub serves, not from the local zip.
set -euo pipefail

cd "$(dirname "$0")/.."

SHIP_ONLY=no
if [ "${1:-}" = "--ship-only" ]; then
	SHIP_ONLY=yes
	shift
fi

VERSION="${1:?usage: ./scripts/publish.sh [--ship-only] <version> <notes-file>}"
VERSION="${VERSION#v}"
NOTES="${2:-}"

TAG="v$VERSION"
REPO="jcalixte/apoena-store"
APP="build/Apoena Store.app"
ZIP="build/ApoenaStore-$VERSION.zip"
TAP="${STORE_TAP:-$(cd .. && pwd)/homebrew-tap}"
CASK="$TAP/Casks/apoena-store.rb"
GH="${GH:-gh}"

die() {
	echo "! $*" >&2
	exit 1
}

WORK="$(mktemp -d -t apoena-store-publish)"
trap 'rm -rf "$WORK"' EXIT

generate_notes() {
	local previous range changed
	previous="$(git describe --tags --abbrev=0 "$TAG^" 2>/dev/null || true)"
	range="${previous:+$previous..}$TAG"

	changed="$(git log --reverse --format='%s' "$range" |
		sed -n -E 's/^(feat|fix|perf|refactor)(\([^)]+\))?: /- /p')"
	[ -n "$changed" ] || changed="- Documentation and packaging."

	printf '## What changed\n\n%s\n\n' "$changed"
	printf 'Signed with a Developer ID, notarized and stapled.\n'
	if [ -n "$previous" ]; then
		printf '\n**Full Changelog**: https://github.com/%s/compare/%s...%s\n' \
			"$REPO" "$previous" "$TAG"
	fi
}

command -v "$GH" >/dev/null || die "gh is not on PATH — set GH=/path/to/gh, or brew install gh."
[ -z "$NOTES" ] || [ -s "$NOTES" ] || die "$NOTES is empty or not there."
[ -d "$TAP/.git" ] || die "No homebrew-tap checkout at $TAP. Set STORE_TAP to it."

[ "$(git symbolic-ref --short HEAD)" = "main" ] || die "Not on main."
[ -z "$(git status --porcelain)" ] || die "The working tree is not clean."
git fetch --tags --quiet origin
git rev-parse --verify --quiet "refs/tags/$TAG" >/dev/null && die "$TAG already exists."
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] ||
	die "HEAD is not origin/main — push or pull first."

[ -z "$(git -C "$TAP" status --porcelain)" ] || die "The tap at $TAP is not clean."
git -C "$TAP" pull --ff-only --quiet

PLIST="Resources/Info.plist"
IN_PLIST="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
if [ "$IN_PLIST" != "$VERSION" ]; then
	[ "$SHIP_ONLY" = no ] ||
		die "Info.plist says $IN_PLIST, not $VERSION, so $ZIP was not built from it. Run without --ship-only."
	BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")"
	/usr/libexec/PlistBuddy \
		-c "Set :CFBundleShortVersionString $VERSION" \
		-c "Set :CFBundleVersion $((BUILD + 1))" \
		"$PLIST"
	git add "$PLIST"
	git commit --quiet -m "chore(release): bump to $VERSION"
	git push --quiet origin main
	echo "→ Info.plist bumped $IN_PLIST → $VERSION (build $((BUILD + 1))), committed and pushed."
fi

if [ "$SHIP_ONLY" = no ]; then
	./scripts/release.sh
fi

[ -f "$ZIP" ] || die "$ZIP is not there. Run without --ship-only, or ./scripts/release.sh."
xcrun stapler validate "$APP" >/dev/null 2>&1 ||
	die "$APP has no notary ticket stapled. ./scripts/release.sh --staple-only finishes that."

git tag "$TAG"
git push origin "$TAG"

if [ -z "$NOTES" ]; then
	NOTES="$WORK/notes.md"
	generate_notes >"$NOTES"
	echo "→ notes, from the commits since the last tag:"
	sed 's/^/  /' "$NOTES"
fi

"$GH" release create "$TAG" "$ZIP" --repo "$REPO" \
	--title "Apoena Store $VERSION" --notes-file "$NOTES"

SERVED="$WORK/served.zip"
curl -fsSL -o "$SERVED" "https://github.com/$REPO/releases/download/$TAG/ApoenaStore-$VERSION.zip"
SHA="$(shasum -a 256 "$SERVED" | cut -d' ' -f1)"
[ "$SHA" = "$(shasum -a 256 "$ZIP" | cut -d' ' -f1)" ] ||
	die "What GitHub is serving is not what was uploaded. The release is up; the cask is not bumped."

[ -f "$CASK" ] || cp packaging/apoena-store.rb "$CASK"

sed -i.bak -E \
	-e "s#(version \")[0-9]+\.[0-9]+\.[0-9]+(\")#\1$VERSION\2#" \
	-e "s#(sha256 \")[0-9a-f]{64}(\")#\1$SHA\2#" \
	"$CASK"
rm -f "$CASK.bak"
grep -q "\"$VERSION\"" "$CASK" && grep -q "$SHA" "$CASK" ||
	die "The cask did not take the bump — $CASK is edited but not committed."

git -C "$TAP" add Casks/apoena-store.rb
git -C "$TAP" commit -m "apoena-store $VERSION"
git -C "$TAP" push

echo "✓ Apoena Store $VERSION — https://github.com/$REPO/releases/tag/$TAG"
echo "  brew upgrade --cask apoena-store reads $SHA"
