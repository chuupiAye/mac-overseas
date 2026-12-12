#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT_APP="${1:-$ROOT/dist/Mac外区伴侣.app}"
BUILD_TMP="$(mktemp -d)"
trap 'rm -rf "$BUILD_TMP"' EXIT

echo "[1/5] Running CompanionCore unit tests..."
swiftc -O -framework Foundation -framework IOKit -framework SystemConfiguration \
  "$ROOT/Sources/CompanionCore.swift" "$ROOT/Tests/main.swift" -o "$BUILD_TMP/tests"
"$BUILD_TMP/tests"

if [ ! -f "$ROOT/AppIcon.icns" ]; then
  echo "[2/5] Generating AppIcon.icns..."
  swift "$ROOT/Tools/make-icon.swift" "$ROOT/AppIcon.icns"
else
  echo "[2/5] Using existing AppIcon.icns"
fi

echo "[3/5] Compiling Universal 2 binaries (arm64 + x86_64)..."
COMMON_FLAGS=(-O -parse-as-library -framework AppKit -framework Foundation -framework IOKit -framework QuartzCore -framework SystemConfiguration)
SOURCES=("$ROOT/Sources/CompanionCore.swift" "$ROOT/Sources/GlassUI.swift" "$ROOT/Sources/main.swift")

# Note: main.swift has top-level entry point, so omit -parse-as-library
BUILD_FLAGS=(-O -framework AppKit -framework Foundation -framework IOKit -framework QuartzCore -framework SystemConfiguration)
swiftc "${BUILD_FLAGS[@]}" -target arm64-apple-macos13.0 "${SOURCES[@]}" -o "$BUILD_TMP/MacOverseas-arm64"
swiftc "${BUILD_FLAGS[@]}" -target x86_64-apple-macos13.0 "${SOURCES[@]}" -o "$BUILD_TMP/MacOverseas-x86_64"
lipo -create -output "$BUILD_TMP/MacOverseas" "$BUILD_TMP/MacOverseas-arm64" "$BUILD_TMP/MacOverseas-x86_64"

echo "[4/5] Assembling app bundle..."
STAGE_APP="$BUILD_TMP/Mac外区伴侣.app"
mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"
cp "$BUILD_TMP/MacOverseas" "$STAGE_APP/Contents/MacOS/MacOverseas"
chmod 755 "$STAGE_APP/Contents/MacOS/MacOverseas"
cp "$ROOT/Info.plist" "$STAGE_APP/Contents/Info.plist"
cp "$ROOT/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/LICENSE" "$STAGE_APP/Contents/Resources/LICENSE"

echo "[5/5] Ad-hoc signing & verifying..."
codesign --force --sign - --entitlements "$ROOT/Entitlements.plist" "$STAGE_APP"
codesign --verify --deep --strict --all-architectures "$STAGE_APP"

mkdir -p "$(dirname "$OUT_APP")"
rm -rf "$OUT_APP"
mv "$STAGE_APP" "$OUT_APP"
lipo -info "$OUT_APP/Contents/MacOS/MacOverseas"
echo "Built: $OUT_APP"
