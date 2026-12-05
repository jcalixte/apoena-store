#!/usr/bin/env bash
# Renders Resources/AppIcon.svg into Resources/AppIcon.icns. Run it after editing the SVG and
# commit both: build.sh only copies the .icns, so a build needs neither rsvg-convert nor iconutil.
#
# Needs rsvg-convert (`brew install librsvg`) and python3.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

for size in 16 32 64 128 256 512 1024; do
	rsvg-convert -w "$size" -h "$size" Resources/AppIcon.svg -o "$WORK/$size.png"
done

# An .icns is a list of (type, length, PNG) after an 'icns' header; iconutil is macOS-only.
python3 -I - "$WORK" Resources/AppIcon.icns <<'PY'
import struct, sys
work, out = sys.argv[1], sys.argv[2]
types = [("icp4", 16), ("icp5", 32), ("ic11", 32), ("icp6", 64), ("ic12", 64), ("ic07", 128),
         ("ic08", 256), ("ic13", 256), ("ic09", 512), ("ic14", 512), ("ic10", 1024)]
body = b""
for kind, size in types:
    png = open(f"{work}/{size}.png", "rb").read()
    body += kind.encode() + struct.pack(">I", len(png) + 8) + png
open(out, "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
PY

echo "→ Resources/AppIcon.icns"
