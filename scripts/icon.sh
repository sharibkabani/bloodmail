#!/bin/sh
# Makes assets/icon.icns from assets/icon.png. Run it when the icon changes. Needs Xcode, for pngcrush.
# iconutil would compress the pictures again, badly, and make the file twice this size.
set -eu
cd "$(dirname "$0")/../assets"
tmp=$(mktemp -d)
word() { printf '%08x' "$1" | xxd -r -p; }
# Each kind of picture the format knows, and its size: https://en.wikipedia.org/wiki/Apple_Icon_Image_format
for kind in ic11:32 ic12:64 ic07:128 ic08:256 ic09:512 ic10:1024; do
  px=${kind#*:}
  sips -z "$px" "$px" icon.png --out "$tmp/$px.png" >/dev/null
  "$(xcrun -f pngcrush)" -q -brute -reduce "$tmp/$px.png" "$tmp/small.png"
  { printf %s "${kind%:*}"; word $(($(stat -f %z "$tmp/small.png") + 8)); cat "$tmp/small.png"; } >> "$tmp/all"
done
{ printf icns; word $(($(stat -f %z "$tmp/all") + 8)); cat "$tmp/all"; } > icon.icns
rm -r "$tmp"
