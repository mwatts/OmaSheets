#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT_DIR="$ROOT/target/blood/ios"
APP_DIR="$OUT_DIR/OmaSheets.app"
DEMO_XLSX="${DEMO_XLSX:-/tmp/omasheets-styled-demo.xlsx}"

if [ -n "${BLOOD_UI_DIR:-}" ]; then
    BLOOD_UI="$BLOOD_UI_DIR"
else
    # Resolve the exact locked pkg/ui tree from Blood's v1/pkgs cache via package.lock.
    BLOOD_UI="$(uv run --no-project python - "$ROOT/package.lock" <<'PY'
import os, re, sys
from pathlib import Path

lock = Path(sys.argv[1]).read_text()
m = re.search(r'name:\s*"ui".*?hash:\s*"blake3:([0-9a-f]+)"', lock, re.S)
cache = Path(os.environ.get("BLOOD_CACHE_DIR", Path.home() / ".cache/blood"))
if m:
    h = m.group(1)
    for cand in (cache / "v1/pkgs" / h, cache / "pkgs" / h):
        if (cand / "mac/metal_mac.m").exists():
            print(cand)
            sys.exit(0)
# Fallback to local blood checkout if cache lookup did not match.
fallback = Path.home() / "code/github/mwatts/blood/pkg/ui"
print(fallback)
PY
)"
fi

if [ ! -f "$BLOOD_UI/mac/metal_mac.m" ]; then
    echo "error: could not locate pkg/ui/mac/metal_mac.m (resolved: $BLOOD_UI)" >&2
    exit 1
fi

mkdir -p "$OUT_DIR"
cd "$ROOT"

blood build omasheets_ui_ios \
    --emit staticlib \
    --target ios-sim-arm64 \
    --emit-header "$OUT_DIR/BloodApp.h" \
    -o "$OUT_DIR/libomasheets_ios.a"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR"

xcrun --sdk iphonesimulator clang -std=c23 -fobjc-arc -Wall -Wextra \
    -target arm64-apple-ios17.4-simulator \
    -I "$OUT_DIR" -I "$BLOOD_UI" -I "$BLOOD_UI/ios" -I "$BLOOD_UI/mac" \
    packages/ui_ios/ios_app/main.m \
    packages/ui_ios/ios_app/OmaSheetsViewController.m \
    "$BLOOD_UI/mac/metal_mac.m" \
    "$OUT_DIR/libomasheets_ios.a" \
    -framework UIKit -framework Metal -framework QuartzCore \
    -framework CoreText -framework CoreGraphics -framework ImageIO \
    -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface \
    -o "$APP_DIR/OmaSheets"

cp packages/ui_ios/ios_app/Info.plist "$APP_DIR/Info.plist"
if [ -f "$DEMO_XLSX" ]; then
    cp "$DEMO_XLSX" "$APP_DIR/demo.xlsx"
fi
codesign --force --sign - "$APP_DIR"
echo "Built $APP_DIR (using $BLOOD_UI)"
