#!/usr/bin/env bash
# Runs tests and the gallery e2e in the OrbStack Linux VM on X11 (SDL and GPU renderers) and Wayland; shots land in build/e2e-linux.
set -euo pipefail
cd "$(dirname "$0")/../.."
vm=${DOUI_LINUX_VM:-vm-1}

COPYFILE_DISABLE=1 tar --exclude build --exclude .git --exclude .cache -cf - . | orb -m "$vm" bash -c 'rm -rf ~/doui && mkdir -p ~/doui && tar -xf - -C ~/doui 2>/dev/null'
orb -m "$vm" bash -s <<'EOF' || status=$?
set -e
cd ~/doui
[ -x ~/.cargo/bin/rustup ] || curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path
export PATH=~/src/Odin:~/.cargo/bin:$PATH
(cd libs/svgr && rustup toolchain install)
[ -f ~/src/Odin/vendor/stb/lib/stb_image.a ] || ~/src/Odin/vendor/stb/src/build_stb.sh unix
LIBS_CACHE=~/.cache/doui/libs libs/build.sh
odin test tests -vet
xvfb-run -a -s "-screen 0 1280x900x24" env SDL_VIDEO_DRIVER=x11 ./tests/e2e.sh
mv build/e2e build/e2e-x11
xvfb-run -a -s "-screen 0 1280x900x24" env SDL_VIDEO_DRIVER=x11 DOUI_RENDERER=gpu ./tests/e2e.sh
mv build/e2e build/e2e-x11-gpu
export XDG_RUNTIME_DIR=/tmp/xdg-$UID
mkdir -p -m 700 "$XDG_RUNTIME_DIR"
weston --backend=headless --socket=wayland-9 --width=1280 --height=900 >/dev/null 2>&1 &
trap 'kill $!' EXIT
sleep 2
env -u DISPLAY WAYLAND_DISPLAY=wayland-9 SDL_VIDEO_DRIVER=wayland ./tests/e2e.sh
mv build/e2e build/e2e-wayland
EOF

rm -rf build/e2e-linux
mkdir -p build/e2e-linux
orb -m "$vm" bash -c 'cd ~/doui/build && tar -cf - e2e-x11 e2e-x11-gpu e2e-wayland 2>/dev/null' | tar -xf - -C build/e2e-linux || true
exit ${status:-0}
