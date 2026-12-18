#!/usr/bin/env nu
# Drives the gallery through the macOS Accessibility API (what VoiceOver uses).
# Needs the terminal to have Accessibility permission. Opens a window briefly.

use apps/build.nu build-apps

def main [] {
	cd ($env.FILE_PWD | path join ..)
	mkdir build
	let apps = build-apps
	if $apps == "" { exit 1 }

	^swiftc -O tests/ax/axprobe.swift -o build/axprobe e> /dev/null
	let job = job spawn { ^$apps --app=gallery o+e> build/a11y-gallery.log }
	sleep 1.5sec
	let pid = ps
		| where ppid == $nu.pid and name == test-apps
		| get pid.0
	try {
		^./build/axprobe $pid ...[
			'expect=AXButton "Primary"'
			'expect=AXButton "Disabled" disabled'
			'frame=AXButton:Primary'
			'hit=AXButton:Secondary'
			'actions=AXButton:Primary'
			'press=AXButton:Primary'
			'expect=Clicked 1 times'
			'focused=AXButton "Primary"'
			'focus=AXButton:Outline'
			'focused=AXButton "Outline"'
			'press=AXStaticText:Forms'
			'expect=AXStaticText value="Forms" focused selected'
			'expect=Heading "Forms"'
			'focus=AXTextField:Name'
			'focused=AXTextField "Name"'
			'set=AXTextField:Name|Grace Hopper'
			'expect=AXTextField "Name" value="Grace Hopper" focused'
			'press=AXCheckBox:I agree to the terms'
			'expect=AXCheckBox "I agree to the terms" value="1"'
			'expect=AXCheckBox/AXSwitch "Email notifications" value="0"'
			'press=AXCheckBox:Email notifications'
			'expect=AXCheckBox/AXSwitch "Email notifications" value="1"'
			'expect=AXSlider "Volume" value="40"'
			'inc=AXSlider:Volume'
			'expect=AXSlider "Volume" value="41"'
			'dec=AXSlider:Volume'
			'dec=AXSlider:Volume'
			'expect=AXSlider "Volume" value="39"'
			'press=AXRadioButton:Team'
			'expect=AXRadioButton "Team" value="1"'
			'press=AXStaticText:Overlays'
			'press=AXButton:Edit profile'
			'expect=AXWindow/AXDialog "Edit profile"'
			'focused=AXTextField "Name"'
			'press=AXButton:Close'
			'focused=AXButton "Edit profile"'
			'watch=AXFocusedUIElementChanged'
			'watch=AXValueChanged'
			'press=AXStaticText:Forms'
			'focus=AXTextField:Email'
			'notified=AXFocusedUIElementChanged'
			'set=AXTextField:Email|a@b.c'
			'notified=AXValueChanged'
			'watch=AXAnnouncementRequested'
			'press=AXButton:Submit'
			'notified=AXAnnouncementRequested:Submitted Grace Hopper'
		]
	} finally {
		try { kill $pid }
		job kill $job
	}
}
