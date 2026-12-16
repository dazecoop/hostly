#!/bin/zsh
# Builds Hostly.app from the Swift package (works with just the Command Line
# Tools). Usage: ./build-app.sh [--debug] [--install] [--open]
#   --install  copies the app to /Applications
set -euo pipefail
cd "${0:A:h}"

VERSION=0.1.0
BUILD=$(git rev-list --count HEAD 2>/dev/null || echo 1)
config=release
install=0
open_after=0
for arg in "$@"; do
  case $arg in
    --debug) config=debug ;;
    --install) install=1 ;;
    --open) open_after=1 ;;
  esac
done

swift build -c $config
bin="$(swift build -c $config --show-bin-path)/Hostly"

app=build/Hostly.app
rm -rf $app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
cp "$bin" $app/Contents/MacOS/Hostly

# App icon: Resources/AppIcon.png (from Scripts/make-icon.swift) → .icns
[[ -f Resources/AppIcon.png ]] || swift Scripts/make-icon.swift Resources/AppIcon.png
if [[ ! -f Resources/AppIcon.icns || Resources/AppIcon.png -nt Resources/AppIcon.icns ]]; then
  iconset=$(mktemp -d)/AppIcon.iconset
  mkdir -p $iconset
  for s in 16 32 128 256 512; do
    sips -z $s $s Resources/AppIcon.png --out $iconset/icon_${s}x${s}.png >/dev/null
    sips -z $((s*2)) $((s*2)) Resources/AppIcon.png --out $iconset/icon_${s}x${s}@2x.png >/dev/null
  done
  iconutil -c icns $iconset -o Resources/AppIcon.icns
fi
cp Resources/AppIcon.icns $app/Contents/Resources/AppIcon.icns

cat > $app/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Hostly</string>
  <key>CFBundleDisplayName</key><string>Hostly</string>
  <key>CFBundleIdentifier</key><string>local.hostly.Hostly</string>
  <key>CFBundleExecutable</key><string>Hostly</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>NSHumanReadableCopyright</key><string>Edit /etc/hosts.</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Hostly uses the administrator prompt to save /etc/hosts.</string>
</dict>
</plist>
PLIST

codesign --force --sign - $app
echo "Built $app ($config)"

if [[ $install == 1 ]]; then
  rm -rf /Applications/Hostly.app
  cp -R $app /Applications/Hostly.app
  app=/Applications/Hostly.app
  echo "Installed $app"
fi
[[ $open_after == 1 ]] && open $app
exit 0
