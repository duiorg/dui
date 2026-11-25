#!/bin/sh
set -eu
command -v wasm-ld >/dev/null || PATH="$(brew --prefix lld@22 2>/dev/null || echo /opt/homebrew/opt/lld@22)/bin:$PATH"
example=$1
out=${2:-build/web/$example}
mode=${3:--o:speed}
mkdir -p "$out/fonts"
odin build "examples/$example" -target:js_wasm32 -collection:libs=build/dist -vet "$mode" -out:"$out/app.wasm"
cp "$(odin root)/core/sys/wasm/js/odin.js" build/dist/doui/web/doui.js build/dist/doui/web/index.html "$out/"
cp examples/gallery/assets/*.ttf "$out/fonts/"
echo "$out"
