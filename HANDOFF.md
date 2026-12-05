# Handoff: implement the Apoena Store plan on the MacBook

This repository is the setup only. Nothing is implemented yet: no Package.swift, no sources, no scripts.

Implement the Plan `apoena-store` (Key 3plbzsy) revision 1 **on the MacBook** (Swift toolchain,
Developer ID in the keychain, notary profile). A Linux container cannot build, sign or notarize (risk R6).

- Reader: https://artefacts.apoena.dev/git.apoena.dev/julien/apoena-store/apoena-store-3plbzsy
- Latest plan for agents:
  `curl -sS -H "Authorization: Bearer $ARTEFACTS_TOKEN" "$ARTEFACTS_URL/api/artefacts/3plbzsy?view=agent"`
- Report progress as the plan's last section says. S1 is currently marked `blocked` (it was picked up
  in a Linux container); set it back to `doing` when you start.

## Already done (part of S1)

- Public Gitea repo `julien/apoena-store` and public GitHub repo `jcalixte/apoena-store`.
- `origin` fetches from Gitea and pushes to both. On a fresh clone, re-add the push URLs:

  ```sh
  git clone ssh://git@git.apoena.dev:22222/julien/apoena-store.git && cd apoena-store
  git remote set-url --add --push origin ssh://git@git.apoena.dev:22222/julien/apoena-store.git
  git remote set-url --add --push origin git@github.com:jcalixte/apoena-store.git
  ```

- `.gitignore` copied from Cran.

Start at the rest of S1: the Cran-shaped skeleton (Package.swift, Info.plist, scripts, ci.yml).

## Plan snapshot (r1)

The text below is a copy of the plan as it was handed off. If the live plan has a newer revision, use that one.

```text
PLAN apoena-store key=3plbzsy r1 · Apoena Store: a macOS catalog for the jcalixte tap
REPO https://git.apoena.dev/julien/apoena-store (work in your checkout of this repository)

BASIS (path@sha: read from your checkout of the Project; URL: fetch only if needed)
B1 https://github.com/jcalixte/cran/tree/4e68615 — Reference layout: SwiftPM package (Core library + executable + tests), scripts/build.sh, release.sh, publish.sh, setup-signing.sh, icon.sh, .github/workflows/ci.yml on macos-15
B2 https://github.com/jcalixte/starkit/blob/921475a/scripts/publish.sh — Release flow: notarize, tag, GitHub release, curl-and-hash, bump version+sha256 in the tap, push. Release notes are '## What changed' + bullets + Full Changelog link
B3 https://github.com/jcalixte/homebrew-tap/tree/330237e — The catalog: Casks/cran.rb, Casks/starkit.rb, Formula/tinyimg.rb, Formula/printboard.rb. Tapped as jcalixte/tap

GOAL A notarized macOS app, Apoena Store, that lists every app and tool in the jcalixte/tap tap (installed or not), explains each one before install, and shows for any outdated item the version gap and the release notes of every version in between, with one button to update. Manual only: it does nothing in the background, has no menu bar item and no notch UI. Art direction: soft, light, dimmed. The implementing agent must run on Julien's MacBook (Swift toolchain, Developer ID in the keychain, notary profile), not in a Linux container.
WHY Julien's macOS apps (Starkit, Cran, CmdTab soon) are only discoverable by already knowing the cask names, and their setup caveats only show in Terminal after install. Friends with Macs should be able to find and install them the way Neo Store does for the Android Apps. [B3]

DECISIONS
D1 Name: chose Apoena Store: display name 'Apoena Store', bundle 'Apoena Store.app', executable ApoenaStore, bundle id dev.apoena.store, cask token apoena-store, repo apoena-store. Why: matches the dev.apoena.* ids of Cran and Starkit and the store.apoena.dev naming of the Android Store. Rejected: apstore / ap-store (reads as Apple's App Store, a mark Apple defends, and confuses every Mac user); Ap'store (the apostrophe breaks the cask token, bundle id, paths and shell quoting, forcing two spellings); Apostore (reads as apostle/apostrophe and loses the Apoena link).
D2 Source of truth and engine: chose the tap is the catalog and brew does every install, upgrade and uninstall; the app owns no index and no server. Why: publish.sh already keeps the casks current, so a second index would only drift. Rejected: own JSON index on store.apoena.dev (a second source of truth publish.sh would also have to bump); Sparkle per app (updates one app at a time and does nothing for discovery). [B2,B3]
D3 Reading the catalog: chose `brew tap-info --json jcalixte/tap` for cask_tokens, formula_names and the tap path, then `brew info --json=v2 --cask <tokens>` and `--formula <names>`; decode with every field optional except token/name. Why: brew resolves #{version} interpolation, installed version, outdated state, caveats and dependencies for us. Rejected: parse the .rb files (Ruby DSL with interpolation; re-implements brew badly); formulae.brew.sh API (only covers homebrew/core and homebrew/cask, not third-party taps).
D4 The update diff: chose GitHub Releases API (owner/repo taken from the item's homepage or url), unauthenticated, keeping every release with installed < version <= latest, newest first; responses cached on disk in ~/Library/Caches/dev.apoena.store with ETag revalidation. Why: publish.sh already writes per-version notes; showing all skipped versions is the point of the diff; ETag 304s don't count against the 60 requests/hour limit. Rejected: latest release notes only (hides what changed in the versions you skipped); CHANGELOG.md per repo (none exist; releases already hold the notes). [B2]
D5 Rendering release notes: chose a small in-house block parser (#..### headings, - / * bullets, paragraphs) with inline Markdown through AttributedString(markdown:, .inlineOnlyPreservingWhitespace). Why: the notes publish.sh writes use only headings, bullets, paragraphs, bold and links. Rejected: MarkdownUI package (would be the first third-party dependency across these apps for three block types); plain text (shows raw ## and ** to friends). [B2]
D6 Project layout and release tooling: chose copy Cran's shape: Package.swift with StoreCore (pure, tested), ApoenaStore (executable, SwiftUI/AppKit), StoreCoreTests; macOS 14; scripts build/release/publish/setup-signing/icon adapted by renaming; CI on GitHub macos-15. Gitea julien/apoena-store is origin with a pushurl to github.com/jcalixte/apoena-store, where releases and CI live. Why: same signing, notarizing and cask-bump flow Julien already runs for Cran and Starkit; casks already point at GitHub releases. Rejected: Xcode project (breaks the shared script-driven build and CI); Gitea Actions on a self-hosted Mac runner (the MacBook would have to be awake for CI; GitHub's macos-15 runners are free for public repos and publish.sh already runs locally). [B1,B2]
D7 Window structure: chose one window with a NavigationStack: a catalog page of cards in sections Updates (only when non-empty, with Update all), Apps (casks) and Tools (formulas), then a detail page per item. Toolbar: refresh (Cmd+R) and a quiet 'Checked just now / Checking...' status. Why: with five or so items, a sidebar would be chrome around almost no content; cards give each app room for its icon and one-line pitch. Rejected: NavigationSplitView with sidebar (three sidebar entries for a handful of items); menu bar popover or notch island (Julien chose a plain app you launch).
D8 Art direction: soft, light, dimmed: chose palette tokens in StoreCore with a light look that is dimmed (warm off-white surfaces around #F3F1EC, cards a step lighter, no pure #FFFFFF or #000000, low-saturation accent) and a dim dark variant (blue-grey around #1E232B, not black) used when the system is dark; SF Pro Rounded for titles, 14 pt card radius, soft diffuse shadows instead of borders, hairline separators at low opacity, motion 150-220 ms ease-out with Reduce Motion respected; every text/background pair tested at >= 4.5:1. Why: 'dimmed' means low glare and muted colour without giving up readability, in both system appearances. Rejected: system default colours (generic, not the requested direction); light only (a bright window in a dark system is the opposite of dimmed).
D9 Running apps and self-update: chose before an upgrade, note whether the item's app (bundle id read from the installed .app Info.plist) is running; after success, relaunch it with NSWorkspace if it is no longer running. The store's own cask has no `uninstall quit:` so brew replaces the bundle while it runs; afterwards a 'Relaunch to finish' button spawns a detached `/bin/sh -c 'sleep 1; open -b dev.apoena.store'` and terminates. Why: Cran and Starkit casks quit the app and drop its login item on uninstall, so an upgrade can leave Cran not listening for Cmd+Shift+4; quitting the store mid-upgrade would kill the brew process. Rejected: leave relaunching to the user (Cran silently stops capturing and nothing says why). [B3]
D10 Missing Homebrew: chose a welcome screen explaining Homebrew in one sentence, the official install command with Copy and Open Terminal buttons, and Check again; never run the installer from the app. Why: the Homebrew installer needs sudo and a TTY; friends need a clear path rather than an error. Rejected: run the installer from the app (it prompts for a password on a terminal the app does not have).

AREAS
A1 Package.swift
A2 Sources/StoreCore/ — catalog decoding, versions, release-note filtering and parsing, palette and contrast: everything pure and tested
A3 Sources/ApoenaStore/ — SwiftUI views, brew runner, GitHub client, relaunch
A4 Tests/StoreCoreTests/ and Tests/Fixtures/
A5 Resources/ — Info.plist, AppIcon.svg, AppIcon.icns
A6 scripts/
A7 .github/workflows/ci.yml
A8 homebrew-tap:Casks/apoena-store.rb
A9 homebrew-tap:icons/ — 512 px PNG per cask, read by the store from the local tap path
A10 homebrew-tap:README.md

STEPS (dependency order; size S<M<L)
S1 [M] Create the repo and the Cran-shaped skeleton that builds a signed empty window | implements D1,D6 | touches A1,A3,A5,A6,A7 [B1]
  do: Create public Gitea julien/apoena-store (tea, SSH port 22222) and public GitHub jcalixte/apoena-store; origin fetches Gitea and has a pushurl for each. Package.swift mirrors Cran's (StoreCore, ApoenaStore, StoreCoreTests, macOS 14, tools 6.0, language mode 5). Info.plist: CFBundleIdentifier dev.apoena.store, CFBundleName/DisplayName 'Apoena Store', CFBundleExecutable ApoenaStore, CFBundleShortVersionString 0.1.0, LSMinimumSystemVersion 14.0. Copy build.sh, release.sh, publish.sh, setup-signing.sh and icon.sh from Cran, renaming CRAN_* vars to STORE_*, the app to 'Apoena Store.app' (quote every path; there is a space) and the zip to ApoenaStore-<version>.zip. Copy ci.yml with the Cran-specific compression steps removed.
S2 [S] App icon | after S1 | implements D8 | touches A5
  do: Resources/AppIcon.svg: a rounded-square tile in the D8 light surface colour with the Tabler 'building-store' outline icon in the accent colour, soft inner shadow; render with scripts/icon.sh and commit both files.
S3 [M] Catalog model and decoding from real brew JSON | after S1 | implements D3 | touches A2,A4
  do: Capture fixtures on the MacBook: `brew tap-info --json jcalixte/tap`, `brew info --json=v2 --cask jcalixte/tap/cran jcalixte/tap/starkit`, `brew info --json=v2 --formula jcalixte/tap/tinyimg jcalixte/tap/printboard`. CatalogItem: kind (app/tool), token, full token, name, desc, homepage, latest version, installed version?, outdated, caveats?, formula dependencies, app bundle name (from the cask's app artifact), minimum macOS. Catalog.build(tapInfo:, casks:, formulas:) sorts Updates, Apps and Tools by name.
S6 [M] Theme: palette tokens, contrast test, type, spacing, card and motion styles | after S1 | implements D8 | touches A2,A3,A4
  do: StoreCore/Palette.swift: sRGB tokens for background, card, text, secondaryText, accent, accentText, separator in light and dim; contrastRatio(a, b) per WCAG 2.x; a test asserting text, secondaryText and accentText reach >= 4.5:1 on background and card in both. App: Color mapping that follows the system appearance, rounded title fonts, CardStyle (14 pt radius, diffuse shadow, no border), Motion constants that collapse to 0 under Reduce Motion.
S4 [M] Brew runner: locate, tap, refresh, run one command at a time | after S3 | implements D2,D3,D10 | touches A3
  do: Find brew from APOENA_STORE_BREW, else /opt/homebrew/bin/brew, else /usr/local/bin/brew; none means the D10 welcome state. Run Process with stdin /dev/null, PATH = brew prefix bin + /usr/bin:/bin:/usr/sbin:/sbin, HOMEBREW_NO_AUTO_UPDATE=1, HOMEBREW_NO_ENV_HINTS=1, HOMEBREW_NO_COLOR=1; stream stdout/stderr lines; an actor serialises commands because brew holds a lock. On launch: if jcalixte/tap is not tapped, `brew tap jcalixte/tap`; load the catalog from local data at once, then `brew update` and reload. A failed command keeps its log and offers 'Copy command' to run it in Terminal (covers sudo prompts).
S5 [M] Versions, release-note range and Markdown blocks, plus the cached GitHub client | after S3 | implements D4,D5 | touches A2,A3,A4
  do: StoreCore: Version parsing tolerant of a leading v and missing patch, compare; githubRepo(from: homepage or url); notesBetween(installed:, latest:, releases:) keeps installed < v <= latest, newest first; parse(markdown:) returns [heading(level, text) | bullet(text) | paragraph(text)]. App: GitHubReleases client on URLSession, GET /repos/{owner}/{repo}/releases?per_page=100, stores body + ETag per repo under ~/Library/Caches/dev.apoena.store/releases, sends If-None-Match, falls back to the cache when offline or rate-limited, and reports 'No release notes published' for repos without releases (printboard).
S10 [S] Tap icons and README | after S2 | implements D7 | touches A9,A10
  do: icons/cran.png from Cran's Resources/AppIcon.svg (rsvg-convert -w 512 -h 512), icons/apoena-store.png from this repo's SVG, icons/starkit.png from the installed bundle (`sips -s format png -Z 512 /Applications/Starkit.app/Contents/Resources/AppIcon.icns --out icons/starkit.png`; Starkit has no SVG). README: a 'Get the Apoena Store' section first, with `brew install --cask jcalixte/tap/apoena-store` and the direct zip link for people without Homebrew.
S7 [L] Catalog page and welcome screen | after S4,S6 | implements D7,D8,D10 | touches A3
  do: Cards show the icon (tap icons/<token>.png, else the installed bundle's icon via NSWorkspace, else SF Symbol app.dashed for apps and terminal for tools), name, desc, and a state pill: Install, Update 1.1.0 -> 1.2.0, or Installed. Updates section with Update all. Loading, empty and error states in the same soft style. Minimum window 720x520.
S8 [L] Detail page: pitch, diff, caveats, needs | after S5,S7 | implements D4,D5,D7,D8 | touches A3
  do: Hero: icon, name, desc, version line ('1.1.0 installed, 1.2.0 available'), primary button (Install / Update / Open; tools get 'Copy command' instead of Open), secondary menu with Uninstall and View on GitHub. Sections: 'What's new since 1.1.0' (one block per release from S5, version + date heading), 'Before you install' (cask caveats, also shown in a confirmation sheet when Install is pressed), 'Needs' (formula dependencies, minimum macOS). A disclosure shows the live brew log while an action runs.
S9 [M] Install, update, uninstall, with relaunch and self-update | after S4,S8 | implements D2,D9 | touches A3
  do: Install: `brew install --cask|--formula <full token>`; Update: `brew upgrade --cask|--formula <full token>`; Update all runs them one by one; Uninstall: `brew uninstall`. Reload the catalog after each. D9 relaunch for running apps; for dev.apoena.store itself show 'Relaunch to finish' instead.
S11 [M] First release 0.1.0 through the tap | after S9,S10 | implements D1,D6,D9 | touches A6,A8 [B2]
  do: Add Casks/apoena-store.rb in Cran's shape (version, placeholder sha256, GitHub release url, name 'Apoena Store', desc, homepage, depends_on macos: :sonoma, app 'Apoena Store.app', zap trash for ~/Library/Caches/dev.apoena.store and the prefs plist) with no `uninstall quit:` (D9). Commit and push it, then `./scripts/publish.sh 0.1.0`, which notarizes, releases and bumps version + sha256.

CHECKS
C1 Unit tests | verifies S3,S5,S6
  run: swift test
  expect: all pass: real-fixture decoding finds cran and starkit as apps and tinyimg and printboard as tools with versions; version range; Markdown blocks; every palette pair >= 4.5:1
C2 Format and build | verifies S1
  run: swift format lint --strict --recursive Sources Tests Package.swift && ./scripts/build.sh debug && codesign --verify --strict --verbose=2 "build/Apoena Store.app"
  expect: no lint output, build succeeds, signature valid, 'Signed with Developer ID Application' printed
C3 Icon in bundle | verifies S2
  run: [ "$(head -c 4 "build/Apoena Store.app/Contents/Resources/AppIcon.icns")" = icns ] && echo ok
  expect: ok, and the Dock shows the store icon instead of the generic one
C4 CI green | verifies S1
  run: gh run list -R jcalixte/apoena-store -L 1
  expect: latest run completed / success
C5 No Homebrew | verifies S4,S7
  run: APOENA_STORE_BREW=/nonexistent "build/Apoena Store.app/Contents/MacOS/ApoenaStore"
  expect: the welcome screen with the official install command, Copy and Open Terminal buttons, and Check again; no error dialog
C6 Old Cran shows the diff | verifies S5,S7,S8
  run: cd "$(brew --repository jcalixte/tap)" && git show 07452af:Casks/cran.rb > Casks/cran.rb && HOMEBREW_NO_AUTO_UPDATE=1 brew reinstall --cask cran && git checkout Casks/cran.rb && open "$OLDPWD/build/Apoena Store.app"
  expect: Updates lists Cran 1.0.1 -> 1.2.0; its page shows 'What's new since 1.0.1' with the 1.2.0 and 1.1.0 notes rendered as headings and bullets, and the caveats under 'Before you install'
C7 Update relaunches Cran | verifies S9
  expect: after C6, with Cran running, pressing Update installs 1.2.0 (`brew info --cask cran` shows 1.2.0 installed), Cran is running again within 5 s, and Cmd+Shift+4 starts a capture
C8 Install shows caveats first | verifies S8,S9
  run: brew uninstall printboard; open "build/Apoena Store.app"
  expect: Install on printboard opens a sheet with its caveats before brew runs; after confirming, `brew list printboard` succeeds and the card shows Installed
C9 Release notes cached | verifies S5
  run: ls ~/Library/Caches/dev.apoena.store/releases
  expect: one file per GitHub repo; with Wi-Fi off, Cran's page still shows its notes
C10 Art direction review | verifies S6,S7,S8
  run: screencapture -w /tmp/store-light.png (system Light), then again as /tmp/store-dim.png (system Dark), on the catalog and on Cran's page
  expect: Julien approves the four screenshots as soft, light and dimmed: no pure white or black surfaces, borderless cards with soft shadows, muted accent, readable text
C11 Tap icons | verifies S10
  run: cd homebrew-tap && sips -g pixelWidth -g pixelHeight icons/*.png
  expect: cran, starkit and apoena-store at 512 x 512, and the store shows them on the cards
C12 Notarized install from the tap | verifies S11
  run: brew update && brew install --cask jcalixte/tap/apoena-store && spctl -a -vvv --type exec "/Applications/Apoena Store.app"
  expect: accepted, source=Notarized Developer ID; first launch opens with no Gatekeeper prompt
C13 Self-update | verifies S9,S11
  expect: after publishing 0.1.1, the installed store lists itself under Updates; Update then 'Relaunch to finish' reopens it at 0.1.1 (About window)

RISKS (likelihood×impact, each 1-3)
R1 3×2 brew upgrade quits a running app or drops its login item, leaving Cran silently off | mitigated by S9,C7
R2 2×2 GitHub's 60 requests/hour unauthenticated limit empties the diff | mitigated by S5,C9
R3 1×2 A brew command waits on a password or prompt with no TTY and hangs | mitigated by S4
R4 2×2 Upgrading the store from inside itself kills the running brew process | mitigated by S9,C13
R5 1×3 brew JSON fields change shape in a Homebrew release | mitigated by S3,C1
R6 2×2 The work is picked up in a Linux container that cannot build, sign or notarize | mitigated by C2
R7 2×2 The dimmed palette loses contrast and gets hard to read | mitigated by S6,C1,C10

PROGRESS (report as you work)
curl -sS -X PUT "$ARTEFACTS_URL/api/artefacts/3plbzsy/progress/<id>" -H "Authorization: Bearer $ARTEFACTS_TOKEN" -H 'content-type: application/json' -d '{"revision":1,"status":"doing"}'
Step status: todo|doing|done|blocked. Check result: pass|fail. Add "output" (last lines) for blocked or fail.
```
