#!/bin/sh
# Publishes the version named in package.blood: builds for every Mac, has Apple notarize it, and puts it on
# GitHub with the feed that tells installed copies about it. REHEARSE=1 stops before Apple and GitHub, and
# leaves the files in .build/release.
#
# Once per Mac: xcrun notarytool store-credentials bloodmail
set -eu
cd "$(dirname "$0")/.."
version=$(sed -n 's/^ *version: "\(.*\)"$/\1/p' package.blood)
notes=$(awk -v v="## $version" '$0 == v { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md | sed '/./,$!d')
out=.build/release
dmg=$out/Bloodmail.dmg
update=$out/Bloodmail-update.dmg
stop() { echo "$1" >&2; exit 1; }

[ -n "$notes" ] || stop "CHANGELOG.md says nothing about $version"
SIGN_ID=${SIGN_ID:-$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { print $2; exit }')}
[ -n "$SIGN_ID" ] || stop "No Developer ID on this Mac"
if [ -z "${REHEARSE:-}" ]; then
  [ -z "${KEY_FILE:-}" ] || stop "KEY_FILE is only for rehearsals"
  [ -z "$(git status --porcelain)" ] || stop "Commit everything first"
  git fetch -q origin && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || stop "Push first, so the release matches the code"
  ! gh release view "v$version" >/dev/null 2>&1 || stop "$version is out already. Raise the version."
  xcrun notarytool history --keychain-profile bloodmail >/dev/null 2>&1 || stop "No Apple sign-in saved. Run: xcrun notarytool store-credentials bloodmail"
fi

# `blood cache prune` also removes the packages the build needs.
blood pkg fetch
export SIGN_ID UNIVERSAL=1
sh scripts/package-mac.sh
rm -rf "$out" && mkdir -p "$out"
stage=$(mktemp -d)
ditto .build/Bloodmail.app "$stage/Bloodmail.app"
ln -s /Applications "$stage/Applications"
# Now and then hdiutil leaves a megabyte of nothing between the compressed pieces. Then it is made again.
for _ in 1 2 3 4 5; do
  hdiutil create -quiet -ov -volname Bloodmail -srcfolder "$stage" -fs HFS+ -format ULMO "$dmg"
  waste=$(($(stat -f %z "$dmg") - $(hdiutil imageinfo "$dmg" | sed -n 's/.*Compressed Bytes: //p')))
  [ "$waste" -gt 200000 ] || break
done
[ "$waste" -le 200000 ] || stop "The disk image has $waste bytes of nothing in it"
rm -r "$stage"
codesign --timestamp --sign "$SIGN_ID" "$dmg"
if [ -z "${REHEARSE:-}" ]; then
  xcrun notarytool submit "$dmg" --keychain-profile bloodmail --wait | tee "$out/apple.txt"
  grep -q 'status: Accepted' "$out/apple.txt" || stop "Apple did not accept it. xcrun notarytool log <id> --keychain-profile bloodmail says why."
  xcrun stapler staple "$dmg"
  spctl --assess --type open --context context:primary-signature "$dmg" || stop "macOS would refuse to open it"
fi

# The same file under another name, so that GitHub counts updates apart from new downloads (scripts/downloads.sh).
cp "$dmg" "$update"
# KEY_FILE is for rehearsals. The real key is in the keychain of the Mac that releases.
if [ -n "${KEY_FILE:-}" ]; then set -- --ed-key-file "$KEY_FILE"; else set -- --account bloodmail; fi
signed=$("$(sh scripts/sparkle.sh)/bin/sign_update" "$@" "$dmg")
cat > "$out/appcast.xml" <<X
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel><title>Bloodmail</title><item>
<title>$version</title>
<pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
<sparkle:version>$version</sparkle:version>
<sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
<description sparkle:format="markdown"><![CDATA[$notes]]></description>
<enclosure url="${FEED_BASE:-https://github.com/sharibkabani/bloodmail/releases/download/v$version}/Bloodmail-update.dmg" type="application/octet-stream" $signed/>
</item></channel></rss>
X
xmllint --noout "$out/appcast.xml"
[ -z "${REHEARSE:-}" ] || { echo "rehearsed $version in $out"; exit 0; }
gh release create "v$version" "$dmg" "$update" "$out/appcast.xml" --title "Bloodmail $version" --notes "$notes"
