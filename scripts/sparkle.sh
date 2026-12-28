#!/bin/sh
# Fetches Sparkle, which installs updates, once, and says where it is. The checksum is the one GitHub
# publishes for the release; change both together.
set -eu
cd "$(dirname "$0")/.."
version=2.11.1
sum=d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98
dir=.build/sparkle-$version
if [ ! -d "$dir" ]; then
  mkdir -p .build
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/s.tar.xz" "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz"
  echo "$sum  $tmp/s.tar.xz" | shasum -a 256 -c - >/dev/null || { echo "Sparkle is not what it should be" >&2; exit 1; }
  mkdir "$tmp/x" && tar xf "$tmp/s.tar.xz" -C "$tmp/x"
  mv "$tmp/x" "$dir"
  rm -r "$tmp"
fi
echo "$dir"
