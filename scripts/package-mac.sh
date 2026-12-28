#!/bin/sh
# Builds dist/Bloodmail.app. Signs ad hoc unless SIGN_ID names an identity.
set -eu
cd "$(dirname "$0")/.."
app=dist/Bloodmail.app
version=$(sed -n 's/^ *version: "\(.*\)"$/\1/p' package.blood)
grep -q "VERSION: str = \"$version\"" settings.blood || { echo "settings.blood and package.blood name different versions"; exit 1; }
rm -rf "$app" && mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
blood build bloodmail.main -o "$app/Contents/MacOS/Bloodmail"
set=$(mktemp -d)/icon.iconset && mkdir "$set"
for s in 16 32 128 256 512; do
  sips -z $s $s assets/icon.png --out "$set/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) assets/icon.png --out "$set/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$set" -o "$app/Contents/Resources/icon.icns"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Bloodmail</string>
<key>CFBundleDisplayName</key><string>Bloodmail</string>
<key>CFBundleIdentifier</key><string>org.bloodmail.app</string>
<key>CFBundleExecutable</key><string>Bloodmail</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSFileQuarantineEnabled</key><true/>
<key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>Email address</string><key>CFBundleURLSchemes</key><array><string>mailto</string></array></dict></array>
</dict></plist>
P
codesign --force --sign "${SIGN_ID:--}" "$app"
echo "built $app"
