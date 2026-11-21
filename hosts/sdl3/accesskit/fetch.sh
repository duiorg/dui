#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
version=0.23.2
sha=c7fa84f8f34fca909f662375737a54f98b17cf9eae51fffd94ab3d9f662e3681
[ -f lib/.version ] && [ "$(cat lib/.version)" = "$version" ] && exit 0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
zip="$tmp/accesskit.zip"
curl -fsSL -o "$zip" "https://github.com/AccessKit/accesskit-c/releases/download/$version/accesskit-c-$version.zip"
echo "$sha  $zip" | shasum -a 256 -c - >/dev/null
unzip -q "$zip" "accesskit-c-$version/lib/macos/*/static/*" "accesskit-c-$version/lib/linux/*/static/*" "accesskit-c-$version/lib/windows/*/msvc/static/*" "accesskit-c-$version/LICENSE-*" -d "$tmp"
rm -rf lib
mv "$tmp/accesskit-c-$version/lib" lib
mv "$tmp/accesskit-c-$version"/LICENSE-* lib/
echo "$version" >lib/.version
