#!/bin/sh
# Builds .build/Bloodmail.app for this kind of Mac, or for every kind with UNIVERSAL=1. Signs ad hoc unless
# SIGN_ID names an identity.
set -eu
cd "$(dirname "$0")/.."
app=.build/Bloodmail.app
version=$(sed -n 's/^ *version: "\(.*\)"$/\1/p' package.blood)
grep -q "VERSION: str = \"$version\"" settings.blood || { echo "settings.blood and package.blood name different versions"; exit 1; }
sparkle=$(sh scripts/sparkle.sh)
rm -rf "$app" && mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
bin="$app/Contents/MacOS/Bloodmail"
if [ -n "${UNIVERSAL:-}" ]; then
  parts=$(mktemp -d)
  blood build bloodmail.main --target arm64-apple-darwin -o "$parts/arm"
  blood build bloodmail.main --target x86_64-apple-darwin -o "$parts/intel"
  lipo -create "$parts/arm" "$parts/intel" -output "$bin"
  rm -r "$parts"
else blood build bloodmail.main -o "$bin"; fi
# Only sandboxed apps need its helpers in XPCServices, and only builders its headers.
fw="$app/Contents/Frameworks/Sparkle.framework"
ditto "$sparkle/Sparkle.framework" "$fw"
rm -rf "$fw/XPCServices" "$fw/Headers" "$fw/PrivateHeaders" "$fw/Modules" "$fw/Versions/B/XPCServices" "$fw/Versions/B/Headers" "$fw/Versions/B/PrivateHeaders" "$fw/Versions/B/Modules"
# The licenses of what is built in ask to travel with it.
tools=$(dirname "$(realpath "$(command -v blood)")")
cat "$sparkle/LICENSE" "$tools/LICENSE" "$tools/UNICODE-LICENSE.txt" "$tools/THIRD-PARTY-NOTICES.md" > "$app/Contents/Resources/Licenses.txt"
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
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSFileQuarantineEnabled</key><true/>
<key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>Email address</string><key>CFBundleURLSchemes</key><array><string>mailto</string></array></dict></array>
<key>SUFeedURL</key><string>https://github.com/sharibkabani/bloodmail/releases/latest/download/appcast.xml</string>
<key>SUPublicEDKey</key><string>C+HKGB++A/ylHPMuGh/BwUD+tjpdXVmEVcEMXcyXVqc=</string>
<key>SUEnableAutomaticChecks</key><true/>
</dict></plist>
P
# Apple only notarizes apps with the hardened runtime and a timestamp, which needs a real identity.
sign() { if [ -n "${SIGN_ID:-}" ]; then codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$1"; else codesign --force --sign - "$1"; fi; }
for part in "$fw/Versions/B/Autoupdate" "$fw/Versions/B/Updater.app" "$fw" "$app"; do sign "$part"; done
codesign --verify --deep --strict "$app"
echo "built $app"
