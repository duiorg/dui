# SY-108..SY-213: window frames and states, display scale, GPU and frame pacing, native menus.

export def items [] {
	[
		{
			id: "SY-108"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Full screen exit restores the previous frame exactly; content is laid out for the new size before the animation ends"
			app: "sy-108"
			not_vm: "macOS in the VM puts the window back where it opened, not where it was moved; a plain AppKit window does the same there, and both keep 100,100 on a real Mac"
			steps: 'idle;window:move|100,100;idle;window:fullscreen;idle;expect-window-state:fullscreen;window:windowed;wait:100;expect-size:@group:Content|=800,600;idle;expect-window-state:normal;expect-window-pos:100,100;expect-window:800,600'
		}
		{
			id: "SY-109"
			rule: "Full screen safe area: with a notched display, content avoids the camera housing and the menu bar height (38 pt on a 14-inch) is accounted for"
			manual: "On a MacBook with a notch (14-inch or 16-inch), open examples/gallery, enter full screen with Ctrl-Cmd-F and move the pointer to the top edge to show the menu bar. No control or text should sit under the notch, and the content top should start below the menu bar height."
		}
		{
			id: "SY-110"
			rule: "Quit in full screen, relaunch: the app restores to full screen when state restore is on"
			app: "sy-108"
			steps: 'idle;window:fullscreen;idle;expect-window-state:fullscreen;relaunch;idle;expect-window-state:fullscreen'
			needs: "dui has no window state restore; relaunch and expect-window-state are proposed steps"
		}
		{
			id: "SY-111"
			not_wayland: "a Wayland client can't place its windows (window:move); sway doesn't maximize floating windows either"
			rule: "Maximised or zoomed state is stored separately from its normal frame; unmaximising restores the earlier size"
			app: "sy-108"
			steps: 'idle;window:move|100,100;window:maximize;idle;expect-window-state:maximized;window:restore;idle;expect-window-state:normal;expect-window-pos:100,100;expect-window:800,600'
		}
		{
			id: "SY-112"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Minimised and maximised states keep the last normal bounds in both DIPs and pixels"
			app: "sy-108"
			steps: 'display:scale=2;idle;window:move|100,100;window:minimize;idle;window:restore;idle;expect-window:800,600;expect-window-px:1600,1200;window:maximize;idle;window:restore;idle;expect-window-pos:100,100;expect-window:800,600;expect-window-px:1600,1200'
		}
		{
			id: "SY-113"
			rule: "Native window tabs (Window > Merge All Windows, Show Tab Bar) work, tab titles update, and the tab bar shows without breaking custom layout"
			manual: "Open examples/gallery and choose File > New Window, then Window > Merge All Windows. The windows should merge into one tabbed window with a tab per window and the tab titles should match the window titles. Choose Window > Show Tab Bar and check the gallery layout still fills the window below the tab bar."
		}
		{
			id: "SY-114"
			rule: "Tabbing identifier groups only windows of the same document type; opt-out windows (alerts, settings) never become tabs"
			manual: "Open examples/gallery, open a second window of the same type and check it can merge as a tab. Open a settings or alert window with Cmd-, or a confirm dialog that opens as a window, and check it never joins the tab group."
		}
		{
			id: "SY-115"
			rule: "Min and max window size are enforced during live resize with a rubber-band stop; the frame never goes below the content minimum"
			app: "sy-108"
			steps: 'window:min|500,400;resizelive:300x200;idle;expect-window:500,400'
			needs: "dui has no window minimum size; window:min and resizelive are proposed steps"
		}
		{
			id: "SY-116"
			rule: "Maximum size does not disable the zoom button incorrectly; zoom goes to the best size"
			app: "sy-108"
			steps: 'window:max|500,400;window:maximize;idle;expect-window:500,400'
			needs: "dui has no window maximum size; window:max is a proposed step"
		}
		{
			id: "SY-117"
			only: "mac"
			rule: "Window aspect ratio or resize increments (if set) are respected during live resize"
			app: "sy-108"
			steps: 'window:aspect|4:3;resizelive:800x800;idle;expect-window-ratio:4:3;window:aspect|0:0;window:increments|100,100;resizelive:830x620;idle;expect-window:800,600'
			needs: "dui has no aspect ratio or resize increment setting"
		}
		{
			id: "SY-118"
			rule: "Live resize redraws every frame at the new content size, with no black or white flash on newly exposed areas and no title bar flicker"
			manual: "Drag the bottom-right corner of examples/gallery back and forth quickly. Each frame should show the content at the new size with no stretching, no flash on the newly exposed area and no flicker in the title bar."
		}
		{
			id: "SY-119"
			rule: "During live resize the render thread draws on the resize tick, and the layer size matches the window size"
			app: "sy-108"
			steps: 'display:scale=2;resizelive:700x500;idle;expect-layer:match;expect-window-px:1400,1000'
		}
		{
			id: "SY-120"
			rule: "Resize anchors content to the correct edge when dragging left or top edges, with no jitter"
			manual: "Drag the left edge of examples/gallery outward and inward, then the top edge. Content pinned to the right or bottom should stay in place relative to that edge, and the layout should not jitter while dragging."
		}
		{
			id: "SY-121"
			rule: "Resizing very small then large allocates GPU resources up to a cap and never crashes"
			app: "sy-108"
			steps: 'size:50x50;idle;size:1200x900;idle;expect-window:1200,900;expect:heading "Window content"'
		}
		{
			id: "SY-122"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Window position and size persist per window ID across launches, including maximised and full-screen state"
			app: "sy-108"
			steps: 'idle;size:640x480;idle;window:move|120,140;idle;relaunch;idle;expect-window:640,480;expect-window-pos:120,140'
			needs: "dui does not save window frames; relaunch is a proposed step"
		}
		{
			id: "SY-123"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Restored frame is clamped to the visible area of a display; a frame fully off-screen (unplugged monitor) is moved onto a display and resized to fit"
			app: "sy-108"
			steps: 'idle;window:move|99999,99999;idle;relaunch;idle;expect-window-on-screen'
			needs: "dui does not save or clamp window frames; relaunch is a proposed step"
		}
		{
			id: "SY-124"
			rule: "Restore handles a display of a different scale or arrangement: DIPs are re-derived from stored pixels where the display matches, else from DIPs"
			manual: "With two displays of different scale (for example a Retina laptop and an external 1x monitor), move examples/gallery to the external display, quit with the window there, then move the laptop display out of the arrangement. Relaunch and check the window is sized the same in points on the laptop, with the pixel size changed only where the display matches."
		}
		{
			id: "SY-125"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Restore never places the title bar under the menu bar or the Dock, so the window can always be dragged"
			app: "sy-108"
			steps: 'idle;window:move|200,-400;idle;relaunch;idle;expect-window-pos:*,>=24;expect-window-on-screen'
			needs: "dui does not save window frames; relaunch is a proposed step"
		}
		{
			id: "SY-126"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Cascading new windows offsets from the key window and wraps back; a new window does not open exactly on top of another unless restored"
			app: "sy-108"
			# Low enough coordinates that the second window fits a small screen instead of wrapping.
			steps: 'window:move|50,50;idle;window:new;idle;expect-windows:2;expect-window-pos:>=51,>=51'
			needs: "dui runs one window; window:new is a proposed step"
		}
		{
			id: "SY-127"
			rule: "Closing the last window: document apps keep running (macOS), single-window utility apps may quit; configured explicitly"
			app: "sy-108"
			steps: 'platform:mac;window:close;wait:300;expect-app:running'
		}
		{
			id: "SY-339"
			rule: "Closing the first of two windows leaves the other open, and closing that one too quits on Linux and Windows"
			app: "sy-108"
			steps: 'idle;window:new;idle;window:close|first;wait:300;expect-app:running;platform:linux;window:close;wait:300;expect-app:quit'
		}
		{
			id: "SY-128"
			only: "mac"
			rule: "Clicking the Dock icon with no windows reopens one (applicationShouldHandleReopen)"
			app: "sy-108"
			steps: 'window:close;wait:300;dock:reopen;idle;expect-windows:1'
		}
		{
			id: "SY-129"
			not_wayland: "a Wayland client can't place its windows (window:move)"
			rule: "Clearing saved window states (reset, or on quit if configured) leaves no stale file and the next launch uses defaults"
			app: "sy-108"
			steps: 'idle;window:move|120,140;idle;state:clear;relaunch;idle;expect-window:800,600;expect-state-file:none'
			needs: "dui has no window state store; state:clear, relaunch and expect-state-file are proposed steps"
		}
		{
			id: "SY-130"
			rule: "A dev reload or relaunch keeps UI state (scroll, selection) when the app opts in; state is not restored in release runs unless requested"
			app: "sy-108"
			steps: 'idle;wheel:@scrollarea:List|-300;idle;expect-offset:@scrollarea:List|*,1..100000;relaunch;idle;expect-offset:@scrollarea:List|*,1..100000'
			needs: "dui has no UI state restore; relaunch is a proposed step"
		}
		{
			id: "SY-131"
			rule: "Moving a window between displays with different scale factors re-rasterises text and images at the new scale within one frame, with no blurry or double-size flash"
			manual: "With two displays of different scale, drag examples/gallery from the Retina display to the external 1x display and back. Text and images should be sharp on each display right after the move, with no double-size flash."
		}
		{
			id: "SY-132"
			rule: "A window straddling two displays draws crisply on both (cross-display scale transitions use the dominant screen)"
			manual: "With two displays of different scale, drag examples/gallery so it straddles both. Text should look sharp on the side with most of the window, and the other side should not be visibly blurry or misplaced."
		}
		{
			id: "SY-133"
			rule: "A colour space change when moving between sRGB and P3 displays updates the layer colour space, and colours stay consistent"
			manual: "Move examples/gallery between an sRGB display and a P3 display, and check that a saturated colour (for example the primary button) looks the same on both, with no shift when the window crosses over."
		}
		{
			id: "SY-134"
			rule: "A display scale change (resolution settings, Retina to scaled) triggers re-layout and reallocation of GPU targets without a restart"
			app: "sy-108"
			steps: 'display:scale=1;idle;display:scale=2;idle;expect-scale:2;expect-layer:match;expect-window:800,600;expect:heading "Window content"'
			needs: "display:scale is a proposed step"
		}
		{
			id: "SY-135"
			rule: "HiDPI crispness: 1 px lines and borders align to device pixels at 1x, 2x and fractional scales, and text is positioned on device pixels"
			app: "sy-108"
			steps: 'display:scale=1;idle;expect-pixel-aligned:@button:Primary;display:scale=2;idle;expect-pixel-aligned:@button:Primary;display:scale=1.5;idle;expect-pixel-aligned:@button:Primary;expect-pixel-aligned:@textbox:Name'
		}
		{
			id: "SY-136"
			rule: "Mouse coordinates are converted with the window's scale; at a fractional scale, hit-testing matches drawing"
			app: "sy-108"
			steps: 'display:scale=1.5;idle;click:@button:Primary;expect:text "Clicks 1";click:@button:Primary;expect:text "Clicks 2"'
		}
		{
			id: "SY-137"
			rule: "Window shadow is present for opaque windows and recomputed when the content shape changes for transparent or custom shaped windows"
			manual: "Look at examples/gallery's window edge against a light and a dark desktop. The opaque window should have a soft shadow. Check the shadow is still right after the window shape changes, if a transparent window is used."
		}
		{
			id: "SY-138"
			rule: "Rounded corners of frameless windows match the system corner radius and clip content, including vibrancy"
			manual: "Frameless windows are not yet in dui. When one exists, check its corners against a system window (corner radius should match) and that content and vibrancy are clipped to the rounded shape."
		}
		{
			id: "SY-139"
			rule: "Translucent sidebar and vibrancy materials blur what is behind the window, use the right material per role, and switch to solid with Reduce Transparency and when inactive"
			manual: "Turn Reduce Transparency on and off in System Settings and see that a sidebar material blurs what is behind the window, then goes solid with Reduce Transparency. Blur should show the desktop behind the window."
		}
		{
			id: "SY-140"
			rule: "Vibrancy follows the window active state: an inactive window dims to the standard solid, except for panels that are always active"
			manual: "Click another app so examples/gallery becomes inactive while it has a sidebar material. The sidebar should dim to the solid inactive colour, and come back when the window is active again."
		}
		{
			id: "SY-141"
			only: "mac"
			rule: "Always-on-top or floating windows hide when the app is hidden, unlike system-level ones"
			app: "sy-108"
			steps: 'window:float;app:hide;wait:300;expect-window-state:hidden'
			needs: "dui has no floating window level; window:float and app:hide are proposed steps"
		}
		{
			id: "SY-142"
			rule: "Windows opened over a full-screen app (panels) appear in the same Space when configured as such"
			manual: "Enter full screen in examples/gallery, then open a floating panel over it. The panel should appear in the full-screen Space when the panel is set to join it. dui has no panel type yet."
		}
		{
			id: "SY-143"
			rule: "Moving between Spaces or Mission Control does not recreate windows or lose GPU state"
			manual: "Move examples/gallery to another Space with Control-Right and back, and open Mission Control. The window should keep its contents and state, with no reload or blank frame."
		}
		{
			id: "SY-144"
			rule: "Stage Manager and window tiling keep resize working at new sizes and do not trigger extra min-size violations"
			manual: "Turn on Stage Manager, then tile examples/gallery to each half of the screen and back. Resizing should follow the tile, with no stuck minimum size or extra min-size stop."
		}
		{
			id: "SY-145"
			rule: "Sheets attach to their parent window, block it modally, move with it, and the parent shows inactive while the sheet is key"
			app: "gallery"
			steps: 'idle;click:@option:Overlays;idle;click:@Edit profile;wait:50;expect:dialog "Edit profile" modal;click:@Open popover;wait:50;expect-not:popover "Dimensions";expect:dialog "Edit profile" modal'
			needs: "dui dialogs are in-window overlays, not native sheets; attaching, moving with the parent and the inactive parent look are not checked"
		}
		{
			id: "SY-146"
			rule: "Modal dialogs and alerts are focusable by keyboard, Esc cancels, Enter triggers the default button, and they are not hidden behind the main window"
			app: "gallery"
			steps: 'idle;click:@option:Overlays;idle;click:@Edit profile;wait:50;expect:textbox "Name" focused;key:tab;key:tab;key:tab;key:tab;expect:textbox "Name" focused;key:esc;expect-not:dialog "Edit profile";expect:button "Edit profile" focused;click:@Delete account;wait:50;key:enter;expect:Account deleted'
		}
		{
			id: "SY-147"
			rule: "Window title shows the document name and proxy icon where applicable; the title updates live and truncates in the middle"
			manual: "dui has no document title or proxy icon yet. When it does, open a document, rename it, and check the title updates live and truncates in the middle when the name is long. Check the proxy icon is shown next to the title."
		}
		{
			id: "SY-148"
			rule: "Window opacity and minimised state are preserved in the app switcher thumbnail and Mission Control"
			manual: "Minimise examples/gallery, then open the app switcher (Cmd-Tab) and Mission Control. The thumbnail should show the window's current contents, and a minimised window should show as minimised."
		}
		{
			id: "SY-149"
			rule: "Screenshot and screen recording: windows excluded with sharingType none do not appear in captures; password or secure windows opt in"
			manual: "dui has no sharing type option yet. When it does, mark a window as not shared, then take a screenshot with Cmd-Shift-5. The window should be missing from the capture, and a secure window should opt in to be captured."
		}
		{
			id: "SY-150"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win: Snap layouts and Aero snap keep live resize correct; DWM shadow and rounded corners (Win11) are preserved on custom frames"
			manual: "On Windows 11, open examples/gallery, hover its maximise button to show the snap layouts and pick one. Live resize should stay correct, and the DWM shadow and rounded corners should remain on the custom frame."
		}
		{
			id: "SY-151"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "linux: Wayland uses client-side decorations or xdg-decoration; the fractional-scale protocol is used; X11 and Wayland both get min and max sizes"
			app: "sy-108"
			steps: 'platform:linux;window:min|500,400;resizelive:300x200;idle;expect-window:500,400;window:max|700,500;resizelive:900x700;idle;expect-window:700,500'
			needs: "min and max sizes are checked here; the decoration and fractional-scale parts need a Wayland session, and window:min, window:max and resizelive are proposed"
		}
		{
			id: "SY-160"
			rule: "VSync: frames present aligned to the display refresh; no tearing in scrolling or resize"
			manual: "Scroll a long list in examples/gallery and drag-resize the window at speed. There should be no horizontal tearing in the content. Look at the frame in slow motion if needed, or capture the screen at 240 fps."
		}
		{
			id: "SY-161"
			rule: "ProMotion or VRR: frame pacing adapts to 120 Hz and drops to the lower rate when idle; animations use real time deltas, not fixed 1/60 steps"
			manual: "On a 120 Hz display, run an animation in examples/gallery and check the frame rate is 120 Hz while it moves, and drops when idle. An animation should take the same time at 60 Hz and 120 Hz, which needs both rates on hardware."
		}
		{
			id: "SY-162"
			rule: "Moving a window to a display with a different refresh rate changes the frame clock, and animations keep the same duration"
			manual: "Move examples/gallery from a 60 Hz display to a 120 Hz display while an animation runs. The frame rate should change to the new display and the animation should finish in the same time."
		}
		{
			id: "SY-163"
			rule: "Nothing changing means zero CPU and zero GPU: no frame loop, and no timer wakeups except real deadlines (caret blink in a focused field, a running animation)"
			clock: "real"
			app: "sy-108"
			# Overlay scrollbars (a trackpad Mac, Linux) flash as the window appears; count after.
			steps: 'idle;wait:2000;frames:mark;wait:2000;expect-frames:0..0'
		}
		{
			id: "SY-164"
			rule: "Idle power: a focused, idle window with no animation records near 0% CPU and no wakeups in Activity Monitor"
			manual: "Focus examples/gallery with nothing animating and open Activity Monitor's Energy tab. CPU should be near 0% and idle wakeups near 0 per second."
		}
		{
			id: "SY-165"
			rule: "An unfocused window with a blinking caret or spinner stops those timers, and hidden spinners do not animate"
			clock: "real"
			app: "sy-108"
			steps: 'idle;click:@textbox:Name;window:blur;idle;expect-caret:@textbox:Name|hidden;frames:mark;wait:1000;expect-frames:0..0'
			needs: "dui has no spinner widget, so the spinner half is not checked; expect-caret is a proposed step"
		}
		{
			id: "SY-166"
			not_wayland: "Wayland doesn't tell a client its window is minimized"
			rule: "Occlusion: when a window is fully covered, minimised, on another Space, or the display sleeps, rendering stops"
			clock: "real"
			app: "sy-108"
			steps: 'idle;window:minimize;wait:300;expect-window-state:minimized;frames:mark;wait:1000;expect-frames:0..0;window:restore;idle'
			needs: "covered and Space cases are not checked here, only minimised"
		}
		{
			id: "SY-167"
			not_wayland: "Wayland doesn't tell a client its window is minimized"
			rule: "Becoming visible again repaints immediately with the current state and no stale frame"
			clock: "real"
			app: "sy-108"
			# The press's paint is at least 360 ms old at the check, so a paint within 300 ms is the
			# restore's. X sends the expose a little after the window reports normal.
			steps: 'idle;window:minimize;wait:300;expect-window-state:minimized;a11y:press|@button:Primary;wait:300;window:restore;expect-window-state:normal;wait:60;expect:text "Clicks 1";expect-paint:300'
		}
		{
			id: "SY-168"
			rule: "App Nap: a hidden or occluded idle app may nap; the app opts out only for active tasks (playback, export) through an activity token that is released after"
			manual: "Hide examples/gallery and leave it idle, then check in Activity Monitor that it is napping. Start a long export or playback task and check the app is not napping, then that the nap resumes after the task ends."
		}
		{
			id: "SY-169"
			rule: "Timers, animation clocks and network pollers tolerate App Nap and sleep: after resume there is no catch-up burst of animations or timers"
			manual: "Start an animation in examples/gallery, put the Mac to sleep or let App Nap run for a minute, then wake it. The animation should continue at its normal pace, with no burst of frames to catch up."
		}
		{
			id: "SY-170"
			rule: "A mouse move over an idle window renders only if a hover change happens (hit-test diff), not for every mouse event"
			clock: "real"
			app: "sy-108"
			# After the overlay scrollbars' appearance flash, as in SY-163.
			steps: 'idle;wait:2000;frames:mark;flood:200|move:780,580;wait:200;expect-frames:0..0'
		}
		{
			id: "SY-171"
			rule: "Input events are coalesced to one render per frame; high-rate mice (1000 Hz) do not cause more than one frame per vsync"
			clock: "real"
			app: "sy-108"
			steps: 'idle;frames:mark;flood:200|wheel:@scrollarea:List|-10;expect-frames:1..2'
		}
		{
			id: "SY-172"
			rule: "The first frame appears quickly after launch and uses the final window size and colour, without a white flash or a wrong-size frame"
			manual: "Launch examples/gallery in dark mode with a screen recording running from the moment of launch. The first frame should be the final size and dark colour, with no white flash and no frame at the wrong size."
		}
		{
			id: "SY-173"
			rule: "The window background is painted by the system with the theme colour before the first GPU frame, preventing a white flash in dark mode"
			manual: "Set the system to dark mode, then launch examples/gallery and record the launch. Before the content appears, the window background should be dark, with no white flash."
		}
		{
			id: "SY-174"
			rule: "GPU device loss, a GPU switch, or eGPU removal recreates all resources and redraws without losing UI state or crashing"
			app: "sy-108"
			steps: 'idle;click:@textbox:Name;type:abc;gpu:lose;idle;expect:textbox "Name" value="abc" focused;click:@button:Primary;expect:text "Clicks 1"'
		}
		{
			id: "SY-175"
			rule: "Out-of-memory in the GPU (texture allocation failure) degrades, with lower resolution or cache eviction, rather than crashing"
			app: "sy-108"
			steps: 'idle;gpu:oom;idle;click:@button:Primary;expect:text "Clicks 1"'
			needs: "gpu:oom is a proposed step"
		}
		{
			id: "SY-176"
			rule: "A display change (hot-plug, resolution, arrangement, mirror) updates the screen list, window placement and scale within a frame"
			app: "sy-108"
			steps: 'display:scale=2;wait:20;expect-scale:2;expect-layer:match;display:changed;idle;expect-window-on-screen;expect-scale:2'
			needs: "the screen list is not exposed, so only scale, layer and placement are checked; display:scale and display:changed are proposed"
		}
		{
			id: "SY-177"
			rule: "System sleep and wake: windows resume rendering, timers and network reconnect, and there is no black or stale window after wake"
			manual: "Put the Mac to sleep with examples/gallery open, wake it, and check the window renders at once with current content, and that timers and network requests resume."
		}
		{
			id: "SY-178"
			rule: "Screen lock and unlock, and fast user switching, pause rendering and resume cleanly"
			manual: "Lock the screen while examples/gallery is open, unlock it and check the window renders the current content. Repeat with fast user switching."
		}
		{
			id: "SY-179"
			rule: "Low Power Mode lowers the frame rate or disables expensive effects (blur, animation) when set"
			manual: "Turn on Low Power Mode in Battery settings, then look at examples/gallery's blur and animations. Frame rate should drop and expensive effects should be off."
		}
		{
			id: "SY-180"
			rule: "Thermal state serious or critical reduces effects or frame rate"
			manual: "Make the Mac hot (a long render or video export) until the thermal state is serious, which dui reads from ProcessInfo. Effects or frame rate should drop, and recover when the state returns to nominal."
		}
		{
			id: "SY-190"
			only: "mac"
			rule: "macOS has a default menu bar with App, File, Edit, View, Window and Help menus, installed even if the app defines none"
			app: "sy-108-menu"
			steps: 'expect-menubar:*,File,Edit,View,Window,Help'
			needs: "dui has no native menu bar; expect-menubar is a proposed step"
		}
		{
			id: "SY-191"
			only: "mac"
			rule: "The App menu has About, Settings (Cmd-,), Hide App (Cmd-H), Hide Others (Opt-Cmd-H), Show All and Quit (Cmd-Q) in standard order"
			app: "sy-108-menu"
			steps: 'expect-menu-item:App|About|enabled;expect-menu-item:App|Settings|key=⌘,;expect-menu-item:App|Hide|key=⌘H;expect-menu-item:App|Hide Others|key=⌥⌘H;expect-menu-item:App|Show All;expect-menu-item:App|Quit|key=⌘Q'
			needs: "dui has no native menu bar; expect-menu-item is a proposed step"
		}
		{
			id: "SY-192"
			only: "mac"
			rule: "The Edit menu contains Undo, Redo, Cut, Copy, Paste, Paste and Match Style, Delete, Select All, Find, Substitutions, Transformations, Start Dictation and Emoji and Symbols"
			app: "sy-108-menu"
			steps: 'expect-menu-item:Edit|Undo;expect-menu-item:Edit|Redo;expect-menu-item:Edit|Cut;expect-menu-item:Edit|Copy;expect-menu-item:Edit|Paste;expect-menu-item:Edit|Paste and Match Style;expect-menu-item:Edit|Delete;expect-menu-item:Edit|Select All;expect-menu-item:Edit|Find;expect-menu-item:Edit|Substitutions;expect-menu-item:Edit|Transformations;expect-menu-item:Edit|Start Dictation;expect-menu-item:Edit|Emoji'
			needs: "dui has no native menu bar; expect-menu-item is a proposed step"
		}
		{
			id: "SY-193"
			only: "mac"
			rule: "Edit menu items act on the focused text field or selection (responder chain), and fall to the document if nothing is focused"
			app: "sy-108-menu"
			steps: 'click:@textbox:Name;paste:hello world;menu:Edit|Select All;expect-sel:@textbox:Name|0,11'
			needs: "dui has no native menu bar; menu:Title|Item is a proposed step"
		}
		{
			id: "SY-194"
			only: "mac"
			rule: "Edit menu items enable or disable per context: Copy is disabled with no selection, Paste with an empty clipboard, and Undo reads Undo Typing and updates on every change"
			app: "sy-108-menu"
			steps: 'click:@textbox:Name;menu:Edit;expect-menu-item:Edit|Copy|disabled;key:esc;clip:abc;menu:Edit;expect-menu-item:Edit|Paste|enabled;key:esc;type:xyz;menu:Edit;expect-menu-item:Edit|Undo Typing|enabled;key:esc'
			needs: "dui has no native menu bar; expect-menu-item is a proposed step"
		}
		{
			id: "SY-195"
			only: "mac"
			rule: "A menu's enabled state updates before the menu opens (validation at tracking begin)"
			app: "sy-108-menu"
			steps: 'click:@textbox:Name;clip:abc;menu:Edit;expect-menu-item:Edit|Paste|enabled;key:esc;clip:;menu:Edit;expect-menu-item:Edit|Paste|disabled;key:esc'
			needs: "dui has no native menu bar; expect-menu-item is a proposed step"
		}
		{
			id: "SY-196"
			only: "mac"
			rule: "The View menu has Show or Hide Toolbar, Customize Toolbar, Show or Hide Sidebar, Enter Full Screen (Ctrl-Cmd-F), and its text toggles update"
			app: "sy-108-menu"
			steps: 'menu:View;expect-menu-item:View|Enter Full Screen|key=⌃⌘F;expect-menu-item:View|Customize Toolbar|enabled;menu:View|Enter Full Screen;wait:500;expect-window-state:fullscreen;menu:View;expect-menu-item:View|Exit Full Screen|enabled;key:esc;window:windowed'
			needs: "dui has no native menu bar or toolbar; expect-menu-item and window:fullscreen are proposed steps"
		}
		{
			id: "SY-197"
			only: "mac"
			rule: "The Window menu has Minimize (Cmd-M), Zoom, Move and Resize or Tile, Bring All to Front, and a list of open windows with a check on the key one"
			app: "sy-108-menu"
			steps: 'expect-menu-item:Window|Minimize|key=⌘M;expect-menu-item:Window|Zoom|enabled;expect-menu-item:Window|Bring All to Front|enabled;expect-menu-item:Window|sy-108-menu|checked'
		}
		{
			id: "SY-198"
			only: "mac"
			rule: "Window menu entries update when windows open, close, retitle or change dirty state"
			app: "sy-108-menu"
			steps: 'window:new;idle;expect-menu-item:Window|sy-108-menu|count=2;window:close;idle;expect-menu-item:Window|sy-108-menu|count=1'
			needs: "dui has no native menu bar and no window title setter, so retitle and dirty state are not covered; window:new is a proposed step"
		}
		{
			id: "SY-199"
			rule: "The Help menu has a search field that finds menu items by name and highlights them"
			app: "sy-108-menu"
			manual: "AppKit only highlights a found item on a real hover or arrow key, which a test process cannot send without stealing focus. Run the sy-108-menu app, open Help, type Copy, and hover or arrow to Edit > Copy under Menu Items: the Edit menu opens with Copy highlighted."
		}
		{
			id: "SY-201"
			only: "mac"
			rule: "A custom Help menu item opens the documentation or links without leaving the app unresponsive"
			app: "sy-108-menu"
			steps: 'expect-menu-item:Help|sy-108-menu Help|count=0;menu:Help|Documentation;wait:500;click:@textbox:Name;type:ok;expect:textbox "Name" value="ok" focused'
			needs: "dui has no native menu bar, so the app cannot add a Help item; menu:Title|Item is a proposed step"
		}
		{
			id: "SY-202"
			only: "mac"
			rule: "Standard shortcuts (Cmd-C, V, X, Z, Shift-Z, A, F, G, W, Q, M, H, comma, N, O, S, P) are bound to the standard menu items and not reassigned"
			app: "sy-108-menu"
			steps: 'expect-menu-item:Edit|Copy|key=⌘C;expect-menu-item:Edit|Paste|key=⌘V;expect-menu-item:Edit|Cut|key=⌘X;expect-menu-item:Edit|Undo|key=⌘Z;expect-menu-item:Edit|Redo|key=⇧⌘Z;expect-menu-item:Edit|Select All|key=⌘A;expect-menu-item:Edit|Find|key=⌘F;expect-menu-item:Window|Minimize|key=⌘M;expect-menu-item:File|Close|key=⌘W;expect-menu-item:App|Quit|key=⌘Q;expect-menu-item:App|Hide|key=⌘H;expect-menu-item:App|Settings|key=⌘,;expect-menu-item:File|New|key=⌘N;expect-menu-item:File|Open|key=⌘O;expect-menu-item:File|Save|key=⌘S;expect-menu-item:File|Print|key=⌘P'
			needs: "dui has no native menu bar; expect-menu-item is a proposed step"
		}
		{
			id: "SY-203"
			rule: "Key equivalents reach the menu before the focused widget for menu-bound commands, and the focused text field gets first chance for editing commands (Cmd-A in a field selects its text, not the items)"
			app: "sy-108-menu"
			steps: 'click:@textbox:Name;type:abc;key:mod+a;expect-sel:@textbox:Name|0,3;key:mod+c;expect-clip:abc'
			needs: "the menu-bound half needs a native menu bar; only the field's Cmd-A and Cmd-C are checked"
		}
		{
			id: "SY-204"
			rule: "Shortcuts the menu does not own (Escape, Tab, arrows, Space) go to the widget, not the menu"
			steps: 'idle;click:@option:Forms;idle;click:@radio:Pro;key:right;expect:radio "Team" focused checked;click:@slider:Volume;key:home;expect:value="0"'
		}
		{
			id: "SY-205"
			only: "mac"
			rule: "A disabled menu item swallows its key equivalent, or lets it pass to the widget, as chosen, but never triggers the action"
			app: "sy-108-menu"
			steps: 'clip:;click:@textbox:Name;type:abc;menu:Edit;expect-menu-item:Edit|Paste|disabled;key:esc;key:mod+v;expect:textbox "Name" value="abc"'
			needs: "dui has no native menu bar; expect-menu-item is a proposed step"
		}
		{
			id: "SY-206"
			rule: "The menu flash (the blink of the chosen item) and highlight appear on selection, and the menu closes before the action runs"
			manual: "Open the Edit menu of a native menu bar with the mouse and choose Copy. The item should blink about twice, the menu should close, and only then should the action run. dui has no native menu bar yet."
		}
		{
			id: "SY-207"
			only: "mac"
			rule: "Menu bar tracking: with a menu open, moving between top-level menus switches menus on hover; Esc closes; Left and Right arrows move across menus"
			app: "sy-108-menu"
			steps: 'menu:Edit;key:right;expect-open-menu:View;key:left;expect-open-menu:Edit;key:esc;expect-open-menu:none'
			needs: "dui has no native menu bar; menu:Title and expect-open-menu are proposed steps; hover switching is not covered"
		}
		{
			id: "SY-208"
			rule: "Menu items support icons (16 pt, template tinted), subtitles, checkmarks, mixed state, key equivalent glyphs in Ctrl Opt Shift Cmd order, and submenus"
			app: "sy-108-menu"
			steps: 'click:@button:Options;wait:50;expect:menuitem "Profile";expect:menuitem "Show grid" checked;expect:menuitem "Export" haspopup;key:esc;platform:mac;click:@button:Options;wait:50;expect-shortcut:@menuitem:Save as|⌃⌥⇧⌘S;key:esc;platform:linux;click:@button:Options;wait:50;expect-shortcut:@menuitem:Save as|Ctrl+Alt+Shift+S;key:esc;platform:windows;click:@button:Options;wait:50;expect-shortcut:@menuitem:Save as|Ctrl+Alt+Shift+S;key:esc'
			needs: "icon tint and size and subtitles are not in the dump; dui menu items have no subtitle or mixed state"
		}
		{
			id: "SY-209"
			rule: "Menu item keyboard glyphs render for special keys (Return, Delete, arrows, F-keys, Space)"
			app: "sy-108-menu"
			steps: 'platform:mac;click:@button:Options;wait:50;expect-shortcut:@menuitem:Confirm|⌘⏎;expect-shortcut:@menuitem:Remove|⌫;expect-shortcut:@menuitem:Previous|⌘←;expect-shortcut:@menuitem:Refresh|F5;expect-shortcut:@menuitem:Play|Space;key:esc;platform:linux;click:@button:Options;wait:50;expect-shortcut:@menuitem:Confirm|Ctrl+Enter;expect-shortcut:@menuitem:Remove|Backspace;expect-shortcut:@menuitem:Previous|Ctrl+Left;expect-shortcut:@menuitem:Refresh|F5;expect-shortcut:@menuitem:Play|Space;key:esc;platform:windows;click:@button:Options;wait:50;expect-shortcut:@menuitem:Confirm|Ctrl+Enter;expect-shortcut:@menuitem:Remove|Backspace;expect-shortcut:@menuitem:Previous|Ctrl+Left;expect-shortcut:@menuitem:Refresh|F5;expect-shortcut:@menuitem:Play|Space;key:esc'
		}
		{
			id: "SY-210"
			rule: "Type-to-select in menus and popup buttons jumps to the item beginning with the typed letters"
			steps: 'idle;click:@option:Menus;idle;click:@Actions;type:l;expect:menuitem "Log out" focused;key:esc;click:@option:Forms;idle;click:@combobox:City;type:ber;wait:100;key:enter;expect:value="Berlin"'
		}
		{
			id: "SY-211"
			rule: "Context menus open on right-click, Ctrl-click and the Menu key or two-finger click, at the pointer, and flip within screen bounds"
			steps: 'idle;click:@option:Menus;idle;rclick:@Right click area;wait:50;expect:menuitem "Back";key:esc;size:900x330;idle;rclick:@Right click area;wait:50;expect-visible:@menuitem:Back;expect-visible:@menuitem:Reload;key:esc;click:@option:Forms;idle;click:@textbox:Name;key:menu;wait:50;expect:menuitem "Copy";key:esc;platform:mac;click:@option:Menus;idle;hold:ctrl;click:@Right click area;hold:;wait:50;expect:menuitem "Back";key:esc'
			needs: "the two-finger click is sent as a right click"
		}
		{
			id: "SY-212"
			rule: "A context menu opened on a selection acts on the selection, not only the clicked item, when the click is inside it"
			app: "sy-108-menu"
			steps: 'click:@textbox:Name;type:hello world;key:mod+a;rclick:@textbox:Name^+20;wait:50;expect-sel:@textbox:Name|0,11;click:@menuitem:Copy;expect-clip:hello world'
		}
		{
			id: "SY-213"
			rule: "A menu opened while the mouse button is down cancels the press, and the control sees the cancel"
			steps: 'idle;click:@option:Menus;idle;press:@Right click area;rclick:@Right click area;wait:50;expect:menuitem "Back";expect-not-state:@group:Right click area|held;release;wait:50;expect-not:text "Last action: Back"'
			needs: "press and release across a menu open are proposed uses of press:@label and release"
		}
	]
}
