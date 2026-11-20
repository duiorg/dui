#!/usr/bin/env bash
# Drives the gallery through the macOS Accessibility API (what VoiceOver uses).
# Needs the terminal to have Accessibility permission. Opens a window briefly.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
flags="-extra-linker-flags:-L/opt/homebrew/opt/sdl3/lib -L/opt/homebrew/opt/sdl3_ttf/lib -Wl,-rpath,/opt/homebrew/opt/sdl3/lib -Wl,-rpath,/opt/homebrew/opt/sdl3_ttf/lib"
odin build examples/gallery -out:build/gallery -o:speed "$flags"
swiftc -O tests/ax/axprobe.swift -o build/axprobe 2>/dev/null
./build/gallery >build/a11y-gallery.log 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null' EXIT
sleep 1.5
./build/axprobe "$pid" \
	'expect=AXButton "Primary"' \
	'expect=AXButton "Disabled" disabled' \
	'frame=AXButton:Primary' \
	'hit=AXButton:Secondary' \
	'actions=AXButton:Primary' \
	'press=AXButton:Primary' \
	'expect=Clicked 1 times' \
	'focused=AXButton "Primary"' \
	'focus=AXButton:Outline' \
	'focused=AXButton "Outline"' \
	'press=AXStaticText:Forms' \
	'expect=AXStaticText "Forms" focused selected' \
	'expect=AXHeading "Forms"' \
	'focus=AXTextField:Name' \
	'focused=AXTextField "Name"' \
	'set=AXTextField:Name|Grace Hopper' \
	'expect=AXTextField "Name" value="Grace Hopper" focused' \
	'press=AXCheckBox:I agree to the terms' \
	'expect=AXCheckBox "I agree to the terms" value="1"' \
	'expect=AXCheckBox/AXSwitch "Email notifications" value="0"' \
	'press=AXCheckBox:Email notifications' \
	'expect=AXCheckBox/AXSwitch "Email notifications" value="1"' \
	'expect=AXSlider "Volume" value="40"' \
	'inc=AXSlider:Volume' \
	'expect=AXSlider "Volume" value="41"' \
	'dec=AXSlider:Volume' \
	'dec=AXSlider:Volume' \
	'expect=AXSlider "Volume" value="39"' \
	'press=AXRadioButton:Team' \
	'expect=AXRadioButton "Team" value="1"' \
	'press=AXStaticText:Overlays' \
	'press=AXButton:Edit profile' \
	'expect=AXGroup/AXApplicationDialog "Edit profile"' \
	'focused=AXTextField "Name"' \
	'press=AXButton:Close' \
	'focused=AXButton "Edit profile"' \
	'watch=AXFocusedUIElementChanged' \
	'watch=AXValueChanged' \
	'press=AXStaticText:Forms' \
	'focus=AXTextField:Email' \
	'notified=AXFocusedUIElementChanged' \
	'set=AXTextField:Email|a@b.c' \
	'notified=AXValueChanged' \
	'watch=AXAnnouncementRequested' \
	'press=AXButton:Submit' \
	'notified=AXAnnouncementRequested:Submitted Grace Hopper'
