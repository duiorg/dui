#!/usr/bin/env bash
printf %s "$DOUI_DO" | $DOUI_SSH 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\doui\tests\windows\run.ps1'
