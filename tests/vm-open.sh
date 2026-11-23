#!/usr/bin/env bash
# Copies this repo into a UTM VM, builds the gallery there and opens it on the VM's screen.
# Usage: tests/vm-open.sh windows|linux
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
windows) vm=doui-win dir=~/VMs/doui-windows ;;
linux) vm=doui-linux dir=~/VMs/doui-linux ;;
*)
	echo "usage: $0 windows|linux"
	exit 1
	;;
esac

if [ "$(osascript -e "tell application \"UTM\" to get status of virtual machine \"$vm\"")" != started ]; then
	osascript -e "tell application \"UTM\" to start virtual machine \"$vm\""
fi
"$dir/wait-ssh.sh" 600 >/dev/null
ssh_vm() { ssh -i ~/.ssh/doui_win -o BatchMode=yes "doui@$(cat "$dir/ip")" "$@"; }

if [ "$1" = windows ]; then
	COPYFILE_DISABLE=1 tar --exclude build --exclude .git --exclude .cache -cf - . | ssh_vm 'Get-Process gallery -ErrorAction SilentlyContinue | Stop-Process; Remove-Item -Recurse -Force C:\doui -ErrorAction SilentlyContinue; New-Item -ItemType Directory C:\doui | Out-Null; tar -xf - -C C:\doui'
	ssh_vm 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\doui\tests\windows\build.ps1 -SkipTests'
	ssh_vm 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\doui\tests\windows\open.ps1'
else
	COPYFILE_DISABLE=1 tar --exclude build --exclude .git --exclude .cache -cf - . | ssh_vm 'pkill -x gallery; rm -rf ~/doui && mkdir ~/doui && tar -xf - -C ~/doui 2>/dev/null'
	ssh_vm 'cd ~/doui && { [ -x ~/.cargo/bin/rustup ] || curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path; } && (cd libs/svgr && ~/.cargo/bin/rustup toolchain install) && { [ -f ~/src/Odin/vendor/stb/lib/stb_image.a ] || ~/src/Odin/vendor/stb/src/build_stb.sh unix; } && PATH=~/.cargo/bin:$PATH LIBS_CACHE=~/.cache/doui/libs libs/build.sh'
	ssh_vm 'cd ~/doui && mkdir -p build && ~/src/Odin/odin build examples/gallery -vet -o:speed -out:build/gallery && XDG_RUNTIME_DIR=/run/user/1000 systemd-run --user --quiet --setenv=WAYLAND_DISPLAY=wayland-0 --working-directory=/home/doui/doui /home/doui/doui/build/gallery'
fi
echo "gallery open in $vm"
