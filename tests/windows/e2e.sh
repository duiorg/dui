#!/usr/bin/env bash
# Runs tests and the gallery e2e in the Windows VM over SSH; shots land in build/e2e-windows.
set -euo pipefail
cd "$(dirname "$0")/../.."
host=${DOUI_WIN_HOST:-doui@$(cat ~/VMs/doui-windows/ip)}
key=${DOUI_WIN_KEY:-~/.ssh/doui_win}
export DOUI_SSH="ssh -i $key -o BatchMode=yes $host"

COPYFILE_DISABLE=1 tar --exclude build --exclude .git --exclude .cache -cf - . | $DOUI_SSH 'Remove-Item -Recurse -Force C:\doui -ErrorAction SilentlyContinue; New-Item -ItemType Directory C:\doui | Out-Null; tar -xf - -C C:\doui'
$DOUI_SSH 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\doui\tests\windows\build.ps1'

DOUI_GALLERY=tests/windows/gallery.sh ./tests/e2e.sh || status=$?

rm -rf build/e2e-windows
mkdir -p build/e2e-windows
cp build/e2e/*.log build/e2e-windows/ 2>/dev/null || true
$DOUI_SSH 'tar -cf - -C C:\doui\build\e2e .' | tar -xf - -C build/e2e-windows
exit ${status:-0}
