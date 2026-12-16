#!/bin/zsh
# Builds Hostly.app and packs it into build/Hostly-<version>.dmg with an
# Applications shortcut, so installing is a drag across.
# Usage: ./make-dmg.sh
set -euo pipefail
cd "${0:A:h}"

./build-app.sh
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" build/Hostly.app/Contents/Info.plist)

staging=$(mktemp -d)/Hostly
mkdir -p "$staging"
cp -R build/Hostly.app "$staging/"
ln -s /Applications "$staging/Applications"

dmg=build/Hostly-$version.dmg
rm -f "$dmg"
hdiutil create -volname "Hostly $version" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$dmg" >/dev/null
echo "Built $dmg"
