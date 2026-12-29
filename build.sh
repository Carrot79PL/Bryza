#!/bin/zsh
# Buduje Bryza.app (Swift + Metal, styl anime)
set -e
cd "$(dirname "$0")"
OUT="Bryza.app"; APP="Bryza.nowa.app"   # stara gra znika dopiero, gdy nowa jest cala
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -o "$APP/Contents/MacOS/Bryza" World.swift Rider.swift Ragdoll.swift Scans.swift Compose.swift Editor.swift Traffic.swift Sheet.swift Game.swift Renderer.swift Replay.swift Endless.swift Tunnel.swift Village.swift LogoData.swift Lang.swift UI.swift main.swift \
  -framework Cocoa -framework Metal -framework MetalKit -framework SpriteKit -framework SceneKit -framework AVFoundation -framework MetalFX -framework MetalPerformanceShaders
cp Shaders.metal Resources/girl.* Resources/rival.* Resources/mini_* Resources/skany.* "$APP/Contents/Resources/"
[ -d Prywatne ] && cp Prywatne/* "$APP/Contents/Resources/"   # prywatne postacie, poza repozytorium
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Bryza</string>
  <key>CFBundleDisplayName</key><string>Bryza</string>
  <key>CFBundleIdentifier</key><string>studio.blueroot.bryza</string>
  <key>CFBundleExecutable</key><string>Bryza</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.17</string>
  <key>CFBundleVersion</key><string>20</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 Tomasz Marchewka STUDIO</string>
</dict></plist>
PL
# podpis powstaje poza Biurkiem, bo iCloud dopisuje tam do plików znaczniki, przez które się nie udaje
TMPA="$(mktemp -d)/Bryza.app"; ditto --noextattr --norsrc "$APP" "$TMPA"; codesign --force -s - "$TMPA" 2>/dev/null; codesign --verify --strict "$TMPA"
rm -rf "$APP"; ditto "$TMPA" "$APP"
rm -rf "$OUT" && mv "$APP" "$OUT"
echo "Gotowe: $(pwd)/$OUT"
