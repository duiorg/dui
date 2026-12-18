#!/usr/bin/env nu
# Runs on the Windows VM's desktop (tests/windows/vm.nu nu tests/windows/test.nu os): apps as a
# user runs them, driven and checked from other processes through Windows itself: UI Automation,
# the clipboard, closing, an OLE file drop, the Microsoft Japanese IME, the system settings and a 150% display scale.
# Prints ok/FAIL per check; shots land in build/windows/os.

const OUT = "build/windows/os"
# The Microsoft IME for Japanese, an input method Windows ships.
const JA_IME = "0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}"

# UI Automation, keys and windows from PowerShell, as another app reaches the app.
const PS = r#'
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type -Name W -Namespace Dui -MemberDefinition @"
[DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
[DllImport("user32.dll")] public static extern bool SystemParametersInfoW(uint a, uint p, IntPtr v, uint f);
[DllImport("user32.dll")] public static extern bool SetCaretBlinkTime(uint ms);
[DllImport("user32.dll")] public static extern IntPtr LoadKeyboardLayoutW(string id, uint flags);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeoutW(IntPtr h, uint m, IntPtr w, string l, uint f, uint t, out IntPtr r);
[DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int size);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
[DllImport("user32.dll")] public static extern IntPtr GetKeyboardLayout(uint thread);
[DllImport("imm32.dll")] public static extern IntPtr ImmGetDefaultIMEWnd(IntPtr h);
[DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
// WM_IME_CONTROL: IMC_SETOPENSTATUS when open is 0 or 1, then IMC_GETOPENSTATUS.
public static long ImeOpen(IntPtr h, int open) {
	IntPtr ime = ImmGetDefaultIMEWnd(h);
	if (open >= 0) SendMessageW(ime, 0x283, (IntPtr)6, (IntPtr)open);
	return (long)SendMessageW(ime, 0x283, (IntPtr)5, IntPtr.Zero);
}
[DllImport("user32.dll")] static extern IntPtr GetOpenClipboardWindow();
[DllImport("user32.dll", EntryPoint = "GetWindowThreadProcessId")] static extern uint WindowProcess(IntPtr h, out uint pid);
public static string ClipboardHolder() {
	IntPtr h = GetOpenClipboardWindow(); uint pid = 0;
	if (h == IntPtr.Zero) return "no window";
	WindowProcess(h, out pid);
	try { return System.Diagnostics.Process.GetProcessById((int)pid).ProcessName; } catch { return "process " + pid; }
}
[DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] public static extern bool SpiInt(uint a, int p, ref int v, uint f);
[DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
public static void Click(int x, int y) {
	SetCursorPos(x, y); System.Threading.Thread.Sleep(200);
	mouse_event(2, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(100); mouse_event(4, 0, 0, 0, IntPtr.Zero);
}
public static void Clicks(int x, int y, int n) {
	SetCursorPos(x, y); System.Threading.Thread.Sleep(200);
	for (int i = 0; i < n; i++) { mouse_event(2, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(30); mouse_event(4, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(60); }
}
[DllImport("user32.dll")] static extern bool OpenClipboard(IntPtr h);
[DllImport("user32.dll")] static extern bool CloseClipboard();
[DllImport("user32.dll")] static extern uint EnumClipboardFormats(uint f);
[DllImport("user32.dll")] static extern IntPtr GetClipboardData(uint f);
[DllImport("user32.dll")] static extern uint RegisterClipboardFormatW([MarshalAs(UnmanagedType.LPWStr)] string name);
[DllImport("kernel32.dll")] static extern IntPtr GlobalLock(IntPtr h);
[DllImport("kernel32.dll")] static extern bool GlobalUnlock(IntPtr h);
[DllImport("kernel32.dll")] static extern UIntPtr GlobalSize(IntPtr h);
// The clipboard's format ids, as Windows lists them, without asking the owner to render any.
public static string Formats() {
	if (!OpenClipboard(IntPtr.Zero)) return "not opened";
	var list = new System.Collections.Generic.List<string>();
	for (uint f = EnumClipboardFormats(0); f != 0; f = EnumClipboardFormats(f)) list.Add(f.ToString());
	CloseClipboard();
	return string.Join("|", list);
}
public static uint Format(string name) { return RegisterClipboardFormatW(name); }
// A format's raw bytes, up to its first NUL.
public static byte[] Bytes(string name) {
	if (!OpenClipboard(IntPtr.Zero)) return null;
	try {
		IntPtr h = GetClipboardData(RegisterClipboardFormatW(name));
		if (h == IntPtr.Zero) return null;
		IntPtr p = GlobalLock(h); int n = (int)GlobalSize(h);
		var b = new byte[n]; Marshal.Copy(p, b, 0, n); GlobalUnlock(h);
		int end = Array.IndexOf(b, (byte)0); if (end >= 0) Array.Resize(ref b, end);
		return b;
	} finally { CloseClipboard(); }
}
// CF_HTML's fragment, cut at the byte offsets its header gives, as Word and browsers read it.
public static string Fragment(byte[] b) {
	string s = System.Text.Encoding.UTF8.GetString(b);
	var a = System.Text.RegularExpressions.Regex.Match(s, "StartFragment:(\\d+)");
	var z = System.Text.RegularExpressions.Regex.Match(s, "EndFragment:(\\d+)");
	if (!a.Success || !z.Success) return "no fragment offsets";
	int start = int.Parse(a.Groups[1].Value), end = int.Parse(z.Groups[1].Value);
	if (start < 0 || end > b.Length || end < start) return "offsets " + start + ".." + end + " outside " + b.Length + " bytes";
	return System.Text.Encoding.UTF8.GetString(b, start, end - start);
}
// The display scale as an offset in Settings' steps from the recommended one.
public static int ScaleOffset() { int v = 0; SpiInt(0x9E, 0, ref v, 0); return v; }
public static void SetScaleOffset(int v) { int r = 0; SpiInt(0x9F, v, ref r, 1); }
public static bool Japanese(IntPtr h) { return ((long)GetKeyboardLayout(GetWindowThreadProcessId(h, IntPtr.Zero)) & 0xffff) == 0x411; }
"@
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Threading; using System.Windows.Forms; using System.Collections.Specialized;
using System.Runtime.InteropServices;
namespace Dui { public static class Drag {
	[DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
	[DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
	// As a person drags a file: the button goes down on a small source window, whose press starts
	// DoDragDrop, then the mouse moves to (x, y) and lets go. The effect, or "timed out".
	public static string Files(string path, int x, int y, int ms) {
		string result = "timed out";
		var thread = new Thread(() => {
			var form = new Form { FormBorderStyle = FormBorderStyle.None, StartPosition = FormStartPosition.Manual,
				Location = new Point(20, 20), Size = new Size(80, 80), TopMost = true, BackColor = Color.Orange };
			form.MouseDown += (s, e) => {
				var data = new DataObject(); var files = new StringCollection(); files.Add(path); data.SetFileDropList(files);
				result = form.DoDragDrop(data, DragDropEffects.Copy).ToString();
				form.Close();
			};
			form.Shown += (s, e) => new Thread(() => {
				Thread.Sleep(500); SetCursorPos(60, 60); Thread.Sleep(200);
				mouse_event(2, 0, 0, 0, IntPtr.Zero);
				for (int i = 1; i <= 20; i++) { Thread.Sleep(50); SetCursorPos(60 + (x - 60) * i / 20, 60 + (y - 60) * i / 20); }
				Thread.Sleep(500); SetCursorPos(x + 1, y); Thread.Sleep(300);
				mouse_event(4, 0, 0, 0, IntPtr.Zero);
			}).Start();
			Application.Run(form);
		});
		thread.SetApartmentState(ApartmentState.STA); thread.IsBackground = true; thread.Start();
		thread.Join(ms);
		return result;
	}
} }
"@
[void][Dui.W]::SetProcessDPIAware()
$A = [System.Windows.Automation.AutomationElement]
$Scope = [System.Windows.Automation.TreeScope]
$True_ = [System.Windows.Automation.Condition]::TrueCondition
function Say($ok, $what, $got) { if ($ok) { "ok   $what" } else { "FAIL $what, got $got" } }
$T = [System.Windows.Automation.ControlType]
# The app's window with its tree; dui's hidden settings window belongs to the process too.
function Win($id) {
	for ($i = 0; $i -lt 240; $i++) {
		$ws = $A::RootElement.FindAll($Scope::Children, (New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, [int]$id)))
		for ($k = 0; $k -lt $ws.Count; $k++) {
			if ($ws[$k].FindAll($Scope::Descendants, $True_).Count -gt 0) { return $ws[$k] }
		}
		Start-Sleep -Milliseconds 500
	}
	throw "no window with a tree for process $id"
}
function Find($w, $name, $type) {
	$c = New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $name)
	if ($type) { $c = New-Object System.Windows.Automation.AndCondition($c, (New-Object System.Windows.Automation.PropertyCondition($A::ControlTypeProperty, $type))) }
	$w.FindFirst($Scope::Descendants, $c)
}
function Wait-Find($w, $name, $sec = 15) {
	for ($i = 0; $i -lt $sec * 4; $i++) { $e = Find $w $name; if ($e) { return $e }; Start-Sleep -Milliseconds 250 }
	$null
}
function Named($w, $prefix) { ($w.FindAll($Scope::Descendants, $True_) | % { $_.Current.Name } | ? { $_ -like "$prefix*" }) -join '|' }
function Set-Dword($path, $name, $value) {
	if ($null -eq $value) { Remove-ItemProperty $path $name -ErrorAction SilentlyContinue }
	else { New-ItemProperty -Path $path -Name $name -PropertyType DWord -Value $value -Force | Out-Null }
}
function Front($w) { [void][Dui.W]::SetForegroundWindow([IntPtr]$w.Current.NativeWindowHandle); Start-Sleep -Milliseconds 400 }
function Keys($w, $keys) { Front $w; [System.Windows.Forms.SendKeys]::SendWait($keys); Start-Sleep -Milliseconds 700 }
# Copies as another app does, retried while something else has the clipboard open.
function Put-Clip($data) {
	for ($i = 0; $i -lt 5; $i++) {
		try { [System.Windows.Forms.Clipboard]::SetDataObject($data, $true, 20, 100); return }
		catch { $holder = [Dui.W]::ClipboardHolder(); Start-Sleep 1 }
	}
	throw "the clipboard stayed open, held by $holder"
}
function Value($e) { $e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value }
function Invoke($e) { $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Shot($path) {
	$b = [System.Windows.Forms.SystemInformation]::VirtualScreen
	$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
	[System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
	$bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
	$bmp
}
function Alive($id) { [bool](Get-Process -Id $id -ErrorAction SilentlyContinue) }
function Wait-Exit($id, $sec = 15) { for ($i = 0; $i -lt $sec * 4; $i++) { if (-not (Alive $id)) { return $true }; Start-Sleep -Milliseconds 250 }; $false }
function Broadcast($what) { $r = [IntPtr]::Zero; [void][Dui.W]::SendMessageTimeoutW([IntPtr]0xffff, 0x1A, [IntPtr]::Zero, $what, 2, 3000, [ref]$r) }
'#

# Every group, or the ones named (uia clipboard close drop ime settings scale rescale).
def main [...groups: string] {
	cd ($env.FILE_PWD | path join ../..)
	mkdir $OUT
	let exes = [[name src]; [gallery examples/gallery] [canvas examples/canvas] [quitter tests/behaviours/apps/sy-336] [settings tests/windows/settings] [restorer tests/behaviours/apps/sy-108]]
		| each {|app| build $app.name $app.src }
	let checks = {
		uia: {|| check-uia }
		clipboard: {|| check-clipboard }
		close: {|| check-close }
		drop: {|| check-drop }
		ime: {|| check-ime }
		settings: {|| check-settings }
		scale: {|| check-scale }
		rescale: {|| check-rescale }
	}
	let names = if ($groups | is-empty) {
		$checks | columns
	} else {
		$groups
	}
	let results = $names
		| each {|name| guard $name ($checks | get $name) }
		| flatten
	for result in $results { print $result }
	let fails = $results
		| where { $in starts-with "FAIL" }
		| length
	if $fails > 0 {
		print $"($fails) check\(s\) failed"
		exit 1
	}
	print "all checks passed"
}

def build [name: string, src: string]: nothing -> string {
	let exe = $"($OUT)/($name).exe"
	let flags = [$"-out:($exe)" -o:minimal -use-separate-modules -define:DUI_TEST=true -collection:libs=.]
	^odin build $src ...$flags
	$exe
}

# A group's lines, or one failure saying where it stopped.
def guard [name: string, body: closure]: nothing -> list<string> {
	let lines = try { do $body } catch {|err| [$"FAIL ($name) stopped: ($err.msg)"] }
	# A group that stopped part way leaves its apps open.
	^powershell -NoProfile -Command "Get-Process gallery,canvas,quitter,settings,restorer -ErrorAction SilentlyContinue | Stop-Process -Force"
		| complete
		| ignore
	$lines
}

# Runs PowerShell with the helpers; its ok/FAIL lines are the checks, anything else is printed.
def ps [script: string]: nothing -> list<string> {
	let res = ^powershell -NoProfile -Command ($PS + "\n" + $script) | complete
	let lines = $res.stdout | lines
	$lines
		| where { not ($in starts-with "ok") and not ($in starts-with "FAIL") }
		| each { print $"  ($in)" }
		| ignore
	if $res.exit_code != 0 {
		let message = $res.stderr
			| lines
			| where { $in != "" }
			| first 3
			| str join " "
		error make {msg: $message}
	}

	$lines | where { ($in starts-with "ok") or ($in starts-with "FAIL") }
}

# Starts the app shown, as a user would; returns its process id.
def --wrapped launch [exe: string, ...args: string]: nothing -> int {
	let path = $exe | path expand
	# Start-Process joins the arguments with spaces, so each is quoted as the C runtime parses it.
	let quoted = $args
		| each { $"'\"($in | str replace --all '"' '\"' | str replace --all "'" "''")\"'" }
		| str join ","
	let argument_list = if ($args | is-empty) {
		""
	} else {
		$" -ArgumentList ($quoted)"
	}
	# The app inherits PowerShell's handles, so its output goes to a file: on a pipe, reading it to
	# the end would wait for the app to quit.
	let id_file = $"($path).id"
	^powershell -NoProfile -Command $"\(Start-Process '($path)'($argument_list) -PassThru -NoNewWindow -RedirectStandardOutput '($path).out' -RedirectStandardError '($path).err'\).Id" o+e> $id_file
	open $id_file
		| str trim
		| into int
}

def stop [id: int] {
	do -i { ^taskkill /F /PID $id }
		| complete
		| ignore
}

# At 150% display scale (two steps up from the VM's recommended 100%): the gallery drawn half as
# large again, its window on screen, and a real click where UI Automation puts a button clicks it.
def check-scale []: nothing -> list<string> {
	let before = ^powershell -NoProfile -Command ($PS + "\n[Dui.W]::ScaleOffset()")
		| str trim
		| into int
	ps "[Dui.W]::SetScaleOffset(2); Start-Sleep 3" | ignore
	let lines = try {
		let id = launch $"($OUT)/gallery.exe"
		let lines = ps $"$w = Win ($id)
			Front $w
			$r = \(Find $w 'Primary' $T::Button\).Current.BoundingRectangle
			Say \($r.Height -ge 44 -and $r.Height -le 52\) 'a 32 px button is 48 px tall' $r.Height
			$wr = $w.Current.BoundingRectangle
			$wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
			Say \($wr.Top -ge $wa.Top - 16 -and $wr.Bottom -le $wa.Bottom + 16\) 'the window fits the work area' \(\"$wr in $wa\"\)
			[Dui.W]::Click\([int]\($r.X + $r.Width / 2\), [int]\($r.Y + $r.Height / 2\)\)
			Say \([bool]\(Wait-Find $w 'Clicked 1 times'\)\) 'a real click where UI Automation puts the button clicks it'
			[void]\(Shot '($OUT)/scale-150.png'\)"
		stop $id
		$lines
	} catch {|err| [$"FAIL scale stopped: ($err.msg)"] }
	ps $"[Dui.W]::SetScaleOffset\(($before)\); Start-Sleep 3" | ignore
	$lines
}

# The display scale changing from 100% to 150%: a running app keeps its size in points and draws
# at the new scale, and a window state saved at 100% (sy-108's app restores) opens as large in points.
def check-rescale []: nothing -> list<string> {
	let before = ^powershell -NoProfile -Command ($PS + "\n[Dui.W]::ScaleOffset()")
		| str trim
		| into int
	let state = $"($OUT)/state" | path expand
	rm -rf $state
	let lines = try {
		let gallery = launch $"($OUT)/gallery.exe"
		let restorer = launch $"($OUT)/restorer.exe" $"--dui-state=($state)"
		# Sizes at 100%; a PowerShell started then would see the 150% ones scaled back to it.
		let sizes = ^powershell -NoProfile -Command ($PS + $"\n$g = Win ($gallery); $r = Win ($restorer)
			$g1 = $g.Current.BoundingRectangle; $r1 = $r.Current.BoundingRectangle
			[void][Dui.W]::PostMessageW\([IntPtr]$r.Current.NativeWindowHandle, 0x10, [IntPtr]::Zero, [IntPtr]::Zero\)
			\"$\($g1.Width\) $\($g1.Height\) $\($r1.Width\) $\($r1.Height\) $\(Wait-Exit ($restorer)\)\"")
			| lines
			| last
			| split row " "
		ps "[Dui.W]::SetScaleOffset(2); Start-Sleep 4" | ignore
		let lines = ps $"$g = Win ($gallery)
			Say \('($sizes.4)' -eq 'True'\) 'sy-108 quits when closed, saving its window'
			$g1 = @{ Width = ($sizes.0); Height = ($sizes.1) }
			$r1 = @{ Width = ($sizes.2); Height = ($sizes.3) }
			Front $g
			$g2 = $g.Current.BoundingRectangle
			Say \([Math]::Abs\($g2.Width - 1.5 * $g1.Width\) -le 24 -and [Math]::Abs\($g2.Height - 1.5 * $g1.Height\) -le 24\) 'a running window keeps its size in points as the scale goes to 150%' \(\"($sizes.0)x($sizes.1) to $\($g2.Width\)x$\($g2.Height\)\"\)
			$b = \(Find $g 'Primary' $T::Button\).Current.BoundingRectangle
			Say \($b.Height -ge 44 -and $b.Height -le 52\) 'and lays out at 150%: a 32 px button is 48 px tall' $b.Height
			[void]\(Shot '($OUT)/rescale-150.png'\)
			$p = Start-Process '($OUT | path expand)/restorer.exe' -ArgumentList '\"--dui-state=($state)\"' -PassThru
			$r = Win $p.Id
			$r2 = $r.Current.BoundingRectangle
			Say \([Math]::Abs\($r2.Width - 1.5 * $r1.Width\) -le 24 -and [Math]::Abs\($r2.Height - 1.5 * $r1.Height\) -le 24\) 'a window saved at 100% reopens at 150% as large in points' \(\"($sizes.2)x($sizes.3) to $\($r2.Width\)x$\($r2.Height\)\"\)
			Stop-Process -Id $p.Id -Force"
		stop $gallery
		$lines
	} catch {|err| [$"FAIL rescale stopped: ($err.msg)"] }
	ps $"[Dui.W]::SetScaleOffset\(($before)\); Start-Sleep 3" | ignore
	$lines
}

# The gallery's tree as a screen reader sees it, and a button pressed through it.
def check-uia []: nothing -> list<string> {
	let id = launch $"($OUT)/gallery.exe"
	let lines = ps $"$w = Win ($id)
		Say \($w.Current.Name -like '*dui gallery'\) 'the window is named after the app' $w.Current.Name
		$T = [System.Windows.Automation.ControlType]
		Say \([bool]\(Find $w 'Primary' $T::Button\)\) 'a button has its label'
		$list = $w.FindFirst\($Scope::Descendants, \(New-Object System.Windows.Automation.PropertyCondition\($A::ControlTypeProperty, $T::List\)\)\)
		Say \([bool]$list\) 'the page list is a list'
		$items = if \($list\) { $list.FindAll\($Scope::Children, \(New-Object System.Windows.Automation.PropertyCondition\($A::ControlTypeProperty, $T::ListItem\)\)\) | % { $_.Current.Name } } else { @\(\) }
		Say \(\($items -contains 'Buttons'\) -and \($items -contains 'Forms'\)\) 'its items are list items with their names' \($items -join '|'\)
		Say \([bool]\(Find $w 'Light' $T::RadioButton\)\) 'a radio button has its label'
		Say \([bool]\(Find $w 'Clicked 0 times' $T::Text\)\) 'a label is text with its words'
		Invoke \(Find $w 'Primary' $T::Button\)
		Say \([bool]\(Wait-Find $w 'Clicked 1 times'\)\) 'invoking the button through UI Automation clicks it'
		[void]\(Shot '($OUT)/uia.png'\)"
	stop $id
	$lines
}

# Text both ways with PowerShell as the other app, then images both ways with sy-336's app, which
# shows what image the clipboard holds and copies one.
def check-clipboard []: nothing -> list<string> {
	let id = launch $"($OUT)/gallery.exe"
	let text = ps $"$w = Win ($id)
		$f = Find $w 'Name' $T::Edit
		$f.SetFocus\(\)
		Set-Clipboard -Value 'from powershell'
		Keys $w '^a^v!'
		Say \(\(Value $f\) -eq 'from powershell!'\) 'text copied in another app pastes into a field' \(Value $f\)
		Keys $w '^a^c'
		$ids = [Dui.W]::Formats\(\) -split '\\|'
		$want = @\(13, [Dui.W]::Format\('dui UTF-8 text'\)\)
		Say \(@\($want | ? { $ids -contains \"$_\" }\).Count -eq 2\) 'a copy offers CF_UNICODETEXT and dui''s UTF-8 text' \($ids -join ','\)
		$got = Get-Clipboard -Raw
		Say \($got -eq 'from powershell!'\) 'text copied from a field pastes in another app' $got
		Keys $w '^akept^a^c'
		[void][Dui.W]::PostMessageW\([IntPtr]$w.Current.NativeWindowHandle, 0x10, [IntPtr]::Zero, [IntPtr]::Zero\)
		Say \(Wait-Exit ($id)\) 'the gallery quits when closed'
		$got = Get-Clipboard -Raw
		Say \($got -eq 'kept'\) 'a copy no app has pasted yet stays after the app quits' $got"
	stop $id

	let id = launch $"($OUT)/gallery.exe"
	let html = ps $"$w = Win ($id)
		Front $w
		$r = \(Find $w 'Document' $T::ListItem\).Current.BoundingRectangle
		[Dui.W]::Click\([int]\($r.X + $r.Width / 2\), [int]\($r.Y + $r.Height / 2\)\)
		$e = Wait-Find $w 'Rich text with mixed styles stays selectable too.'
		$r = $e.Current.BoundingRectangle
		[Dui.W]::Clicks\([int]\($r.X + 20\), [int]\($r.Y + $r.Height / 2\), 3\)
		Keys $w '^c'
		$b = [Dui.W]::Bytes\('HTML Format'\)
		$frag = if \($b\) { [Dui.W]::Fragment\($b\) } else { 'no HTML Format' }
		Say \($frag -match '<b>mixed styles</b>'\) 'a styled copy reaches other apps as CF_HTML, its header offsets marking the fragment' $frag
		$got = Get-Clipboard -Raw
		Say \($got -match '^Rich text with mixed styles'\) 'with its plain text' $got"
	stop $id

	let id = launch $"($OUT)/quitter.exe"
	let image = ps $"$w = Win ($id)
		Invoke \(Find $w 'Copy image'\)
		for \($i = 0; $i -lt 40; $i++\) {
			Start-Sleep -Milliseconds 250
			$formats = [System.Windows.Forms.Clipboard]::GetDataObject\(\).GetFormats\(\) -join '|'
			if \($formats -match 'PNG'\) { break }
		}
		Say \($formats -match '\(^|\\|\)PNG\(\\||$\)'\) 'an image copied in the app reaches another app as PNG' $formats
		$bmp = New-Object System.Drawing.Bitmap 8, 8
		[System.Windows.Forms.Clipboard]::Clear\(\)
		Front $w
		[void]\(Wait-Find $w 'Clipboard image: none'\)
		$dib = New-Object System.Windows.Forms.DataObject
		$dib.SetData\([System.Windows.Forms.DataFormats]::Bitmap, $bmp\)
		Put-Clip $dib
		Front $w
		$seen = $false
		for \($i = 0; $i -lt 60 -and -not $seen; $i++\) { Start-Sleep -Milliseconds 250; $n = Named $w 'Clipboard image'; $seen = $n -and $n -notlike '*none' }
		Say $seen 'a bitmap-only image \(CF_DIB\) copied in another app reaches the app' \(Named $w 'Clipboard image'\)
		$ms = New-Object System.IO.MemoryStream
		$bmp.Save\($ms, [System.Drawing.Imaging.ImageFormat]::Png\)
		$data = New-Object System.Windows.Forms.DataObject
		$data.SetData\('PNG', $ms\)
		Put-Clip $data
		Front $w
		Say \([bool]\(Wait-Find $w 'Clipboard image: image/png'\)\) 'a PNG copied in another app reaches the app' \(Named $w 'Clipboard image'\)"
	stop $id
	$text
		| append $html
		| append $image
}

# Alt+F4 and WM_CLOSE: an app that watches quit_requested is asked and stays; one that doesn't quits.
def check-close []: nothing -> list<string> {
	let quitter = launch $"($OUT)/quitter.exe"
	let asked = ps $"$q = Win ($quitter)
		[void][Dui.W]::PostMessageW\([IntPtr]$q.Current.NativeWindowHandle, 0x10, [IntPtr]::Zero, [IntPtr]::Zero\)
		Say \(\([bool]\(Wait-Find $q 'Asked to quit: 1'\)\) -and \(Alive ($quitter)\)\) 'WM_CLOSE asks an app that watches quit, which stays'
		Keys $q '%{F4}'
		Say \(\([bool]\(Wait-Find $q 'Asked to quit: 2'\)\) -and \(Alive ($quitter)\)\) 'Alt+F4 asks an app that watches quit, which stays'
		Invoke \(Find $q 'Quit now'\)
		Say \(Wait-Exit ($quitter)\) 'the app quits once it says so'"
	stop $quitter
	let gallery = launch $"($OUT)/gallery.exe"
	let alt_f4 = ps $"$g = Win ($gallery)
		Keys $g '%{F4}'
		Say \(Wait-Exit ($gallery)\) 'Alt+F4 quits an app that does not watch quit'"
	stop $gallery
	let canvas = launch $"($OUT)/canvas.exe"
	let close = ps $"$c = Win ($canvas)
		[void][Dui.W]::PostMessageW\([IntPtr]$c.Current.NativeWindowHandle, 0x10, [IntPtr]::Zero, [IntPtr]::Zero\)
		Say \(Wait-Exit ($canvas)\) 'WM_CLOSE quits an app that does not watch quit'"
	stop $canvas
	$asked
		| append $alt_f4
		| append $close
}

# A file dropped on the canvas example by OLE drag and drop, as Explorer does it (CF_HDROP): with
# the left button pressed on a source window, moved over the canvas and let go there. The canvas's
# drop region adds a card named after the file, which the app checks in its own tree.
def check-drop []: nothing -> list<string> {
	let ready = $"($OUT)/drop-ready" | path expand
	rm -f $ready
	let file = "examples/gallery/assets/landscape.png" | path expand
	# SDL's log says whether it took OLE drops or fell back to WM_DROPFILES.
	let id = with-env {SDL_LOGGING: "video=info,input=trace"} {
		launch $"($OUT)/canvas.exe" --dui-show --dui-clock=real $'--dui-do=idle;file-write:($ready)|1;wait-real:20000;expect:text "landscape.png"'
	}
	for _ in 1..600 {
		if ($ready | path exists) { break }

		sleep 100ms
	}
	let lines = ps $"$w = Win ($id)
		Front $w
		$r = $w.Current.BoundingRectangle
		$x = [int]\($r.X + $r.Width / 2\); $y = [int]\($r.Y + $r.Height / 2\)
		$effect = [Dui.Drag]::Files\('($file)', $x, $y, 15000\)
		Say \($effect -eq 'Copy'\) 'the app takes the drop as a copy' $effect"
	let exited = (ps $"Say \(Wait-Exit ($id) 40\) 'the app ran its checks'")
	let out = open --raw $"($OUT)/canvas.exe.out" | lines
	stop $id
	let dropped = if ('ok   expect text "landscape.png"' in $out) {
		"ok   a file dropped by OLE drag and drop lands in the drop region"
	} else {
		let sdl = open --raw $"($OUT)/canvas.exe.err"
			| lines
			| where { $in =~ '(?i)drag|drop|ole' }
			| str join '; '
		let got = $out
			| where { $in =~ '^(ok|FAIL)' }
			| str join '; '
		$"FAIL a file dropped by OLE drag and drop lands in the drop region, got ($got) \(SDL: ($sdl)\)"
	}
	$lines
		| append $exited
		| append $dropped
}

# Japanese with the Microsoft IME, which Windows ships: romaji composes in the field, Space
# converts, Enter commits. The composed text isn't the field's value until it's committed.
def check-ime []: nothing -> list<string> {
	let langs = ^powershell -NoProfile -Command "(Get-WinUserLanguageList).LanguageTag -join ','" | str trim
	if not ($langs | str contains "ja") {
		^powershell -NoProfile -Command "$l = Get-WinUserLanguageList; $l.Add('ja-JP'); Set-WinUserLanguageList $l -Force"
	}
	# The IME itself, a download from Windows Update; it needs an elevated session.
	let typing = "Language.Basic~~~ja-JP~0.0.1.0"
	if (^powershell -NoProfile -Command $"\(Get-WindowsCapability -Online -Name ($typing)\).State" | str trim) != "Installed" {
		^powershell -NoProfile -Command $"Add-WindowsCapability -Online -Name ($typing) | Out-Null"
	}
	# The Microsoft IME as the default input method, so the app starts with it.
	let previous = ^powershell -NoProfile -Command "(Get-WinDefaultInputMethodOverride).InputMethodTip" | str trim
	^powershell -NoProfile -Command $"Set-WinDefaultInputMethodOverride -InputTip '($JA_IME)'"
	let id = launch $"($OUT)/gallery.exe"
	let lines = ps $"$w = Win ($id)
		$f = Find $w 'Name' $T::Edit
		$f.SetFocus\(\)
		Front $w
		$h = [IntPtr]$w.Current.NativeWindowHandle
		$hkl = [Dui.W]::LoadKeyboardLayoutW\('00000411', 1\)
		[void][Dui.W]::PostMessageW\($h, 0x50, [IntPtr]::Zero, $hkl\)
		Start-Sleep 1
		# Win+Space, the input switcher, if the request left English on.
		for \($i = 0; $i -lt 3 -and -not [Dui.W]::Japanese\($h\); $i++\) {
			[Dui.W]::keybd_event\(0x5B, 0, 0, [IntPtr]::Zero\); [Dui.W]::keybd_event\(0x20, 0, 0, [IntPtr]::Zero\)
			[Dui.W]::keybd_event\(0x20, 0, 2, [IntPtr]::Zero\); [Dui.W]::keybd_event\(0x5B, 0, 2, [IntPtr]::Zero\)
			Start-Sleep 2
			Front $w
		}
		'  input language Japanese: ' + [Dui.W]::Japanese\($h\)
		[Dui.W]::keybd_event\(0x16, 0, 0, [IntPtr]::Zero\); [Dui.W]::keybd_event\(0x16, 0, 2, [IntPtr]::Zero\)
		Start-Sleep 1
		'  IME open: ' + [Dui.W]::ImeOpen\($h, 1\)
		Keys $w 'nihon'
		Start-Sleep 1
		[void]\(Shot '($OUT)/ime-composing.png'\)
		Say \(\(Value $f\) -eq ''\) 'composing text is not yet the value' \(Value $f\)
		Keys $w ' '
		Start-Sleep 1
		[void]\(Shot '($OUT)/ime-converting.png'\)
		Keys $w '{ENTER}'
		Start-Sleep 1
		[void]\(Shot '($OUT)/ime-committed.png'\)
		Say \(\(Value $f\) -eq '日本'\) 'Enter commits the converted text' \(Value $f\)
		[Dui.W]::keybd_event\(0x1A, 0, 0, [IntPtr]::Zero\); [Dui.W]::keybd_event\(0x1A, 0, 2, [IntPtr]::Zero\)
		[void][Dui.W]::PostMessageW\($h, 0x50, [IntPtr]::Zero, [Dui.W]::LoadKeyboardLayoutW\('00000409', 1\)\)"
	stop $id
	^powershell -NoProfile -Command $"Set-WinDefaultInputMethodOverride -InputTip '($previous)'"
	$lines
}


# Settings changed the way the Settings app changes them, then read back from a running app
# (tests/windows/settings prints what dui sees on each change). Each goes back afterwards.
def check-settings []: nothing -> list<string> {
	let out = $"($OUT)/settings.exe.out" | path expand
	let id = launch $"($OUT)/settings.exe"
	let lines = ps $"$w = Win ($id)
		function Seen\($what\) { for \($i = 0; $i -lt 40; $i++\) { $l = Get-Content '($out)' -Tail 1; if \($l -match $what\) { return $true }; Start-Sleep -Milliseconds 250 }; $false }
		function Last { Get-Content '($out)' -Tail 1 }
		$p = 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize'
		$light = \(Get-ItemProperty $p\).AppsUseLightTheme
		Set-Dword $p AppsUseLightTheme 0; Broadcast 'ImmersiveColorSet'
		$dark = Seen 'dark=true'
		$v = 0; [void][Dui.W]::DwmGetWindowAttribute\([IntPtr]$w.Current.NativeWindowHandle, 20, [ref]$v, 4\)
		Say $dark 'dark mode follows the system' \(Last\)
		Say \($v -eq 1\) 'the title bar turns dark with it' $v
		Set-Dword $p AppsUseLightTheme 1; Broadcast 'ImmersiveColorSet'
		Say \(Seen 'dark=false'\) 'and back to light' \(Last\)
		Set-Dword $p AppsUseLightTheme $light; Broadcast 'ImmersiveColorSet'

		$on = \(Get-ItemProperty $p\).EnableTransparency
		Set-Dword $p EnableTransparency 0; Broadcast 'ImmersiveColorSet'
		Say \(Seen 'reduce_transparency=true'\) 'transparency effects off reduces transparency' \(Last\)
		Set-Dword $p EnableTransparency $on; Broadcast 'ImmersiveColorSet'

		$d = 'HKCU:\\Software\\Microsoft\\Windows\\DWM'
		$accent = \(Get-ItemProperty $d\).AccentColor
		Set-Dword $d AccentColor \([int]0xff3c14dc\); Broadcast 'ImmersiveColorSet'
		Say \(Seen 'accent=red'\) 'a red accent colour reads as red' \(Last\)
		Set-Dword $d AccentColor \([int]0xff7a3a00\); Broadcast 'ImmersiveColorSet'
		Say \(Seen 'accent=blue'\) 'a blue one as blue' \(Last\)
		Set-Dword $d AccentColor $accent; Broadcast 'ImmersiveColorSet'

		$a = 'HKCU:\\Control Panel\\Accessibility'
		$dynamic = \(Get-ItemProperty $a\).DynamicScrollbars
		Set-Dword $a DynamicScrollbars 0; Broadcast 'Control Panel\\Accessibility'
		Say \(Seen 'scrollbars_auto_hide=false'\) 'always show scroll bars keeps them shown' \(Last\)
		Set-Dword $a DynamicScrollbars 1; Broadcast 'Control Panel\\Accessibility'
		Say \(Seen 'scrollbars_auto_hide=true'\) 'and off again hides them' \(Last\)
		if \($null -ne $dynamic\) { Set-Dword $a DynamicScrollbars $dynamic; Broadcast 'Control Panel\\Accessibility' }

		[void][Dui.W]::SystemParametersInfoW\(0x1043, 0, [IntPtr]0, 3\)
		Say \(Seen 'reduced_motion=true'\) 'animation effects off reduces motion' \(Last\)
		[void][Dui.W]::SystemParametersInfoW\(0x1043, 0, [IntPtr]1, 3\)
		Say \(Seen 'reduced_motion=false'\) 'and on again' \(Last\)

		$click = [System.Windows.Forms.SystemInformation]::DoubleClickTime
		[void][Dui.W]::SystemParametersInfoW\(0x20, 700, [IntPtr]0, 3\)
		Say \(Seen 'double_click=0.700'\) 'the double-click time' \(Last\)
		[void][Dui.W]::SystemParametersInfoW\(0x20, $click, [IntPtr]0, 3\)

		[void][Dui.W]::SetCaretBlinkTime\(300\); Broadcast 'Control Panel\\Desktop'
		Say \(Seen 'caret_blink=0.300'\) 'the cursor blink rate' \(Last\)
		[void][Dui.W]::SetCaretBlinkTime\(530\); Broadcast 'Control Panel\\Desktop'

		$hc = New-Object byte[] 16
		[BitConverter]::GetBytes\([uint32]16\).CopyTo\($hc, 0\)
		[BitConverter]::GetBytes\([uint32]1\).CopyTo\($hc, 4\)
		$m = [System.Runtime.InteropServices.Marshal]::AllocHGlobal\(16\)
		[System.Runtime.InteropServices.Marshal]::Copy\($hc, 0, $m, 16\)
		[void][Dui.W]::SystemParametersInfoW\(0x43, 16, $m, 3\)
		Say \(Seen 'forced_colors=true' \) 'high contrast turns on forced colours' \(Last\)
		[void]\(Shot '($OUT)/high-contrast.png'\)
		[BitConverter]::GetBytes\([uint32]0\).CopyTo\($hc, 4\)
		[System.Runtime.InteropServices.Marshal]::Copy\($hc, 0, $m, 16\)
		[void][Dui.W]::SystemParametersInfoW\(0x43, 16, $m, 3\)
		Say \(Seen 'forced_colors=false'\) 'and off again' \(Last\)"
	stop $id
	$lines
}
