# Saves the whole screen as a PNG through .NET's System.Drawing (Windows has no screenshot
# command), with --app shown first for --wait: under x64 emulation on lavapipe its first frame
# takes over 10 seconds. Run it on the desktop (desktop.nu); from SSH there is no screen to
# capture. The app draws with Vulkan on lavapipe (lavapipe.nu), or with --d3d12 as SDL picks.
# --scale 150 sets the display scale (%) for the shot as Settings does, and puts it back after.
use lavapipe.nu use-lavapipe

# Settings' scale steps. Windows takes one as an offset from the display's recommended step,
# which is 100% for the VM's display (--recommended otherwise).
const STEPS = [100 125 150 175 200 225 250 300 350 400 450 500]

const DPI = r#'Add-Type -Name Dpi -Namespace Dui -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); [DllImport("user32.dll")] public static extern bool SystemParametersInfoW(uint a, int p, ref int v, uint f);''#

def main [
	out_path: string
	--app: string
	--wait: duration = 45sec
	--d3d12
	--scale: int
	--recommended: int = 100
] {
	let out = $out_path | path expand
	mkdir ($out | path dirname)
	if not $d3d12 {
		use-lavapipe
	}
	let previous_offset = if $scale != null {
		set-scale $scale $recommended
	} else {
		null
	}
	let job_id = if $app != null {
		job spawn { ^$app }
	} else {
		null
	}
	if $job_id != null {
		sleep $wait
		if $job_id not-in (job list | get id) {
			if $previous_offset != null {
				set-offset $previous_offset
			}

			error make {msg: $"($app) quit before the capture"}
		}
	}
	let script = [
		r#'Add-Type -AssemblyName System.Windows.Forms, System.Drawing'#
		$DPI
		# Unaware of DPI scaling, it would get the screen's scaled-down size.
		r#'[void][Dui.Dpi]::SetProcessDPIAware()'#
		r#'$b = [System.Windows.Forms.SystemInformation]::VirtualScreen'#
		r#'$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height'#
		r#'[System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)'#
		$"$bmp.Save\('($out)', [System.Drawing.Imaging.ImageFormat]::Png\)"
	]
		| str join "; "
	^powershell -NoProfile -Command $script
	if $job_id != null {
		job kill $job_id
	}

	if $previous_offset != null {
		set-offset $previous_offset
	}
}

# Sets the scale; returns the offset it replaced.
def set-scale [percent: int, recommended: int]: nothing -> int {
	let index_of = {|step|
		$STEPS
			| enumerate
			| where item == $step
			| get -o index.0
	}
	let percent_index = do $index_of $percent
	let recommended_index = do $index_of $recommended
	if $percent_index == null or $recommended_index == null {
		error make {msg: $"scales are ($STEPS | str join ', ')"}
	}
	let previous_offset = ^powershell -NoProfile -Command $"($DPI); $v = 0; [void][Dui.Dpi]::SystemParametersInfoW\(0x9E, 0, [ref]$v, 0\); $v"
		| str trim
		| into int
	set-offset ($percent_index - $recommended_index)
	$previous_offset
}

def set-offset [offset: int] {
	^powershell -NoProfile -Command $"($DPI); $v = 0; [void][Dui.Dpi]::SystemParametersInfoW\(0x9F, ($offset), [ref]$v, 1\)"
	sleep 3sec
}
