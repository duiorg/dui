# SY-214..SY-335: menus, keyboard input sources, clipboard, drag and drop, documents, lifecycle, notifications, dock, displays.

const MENUS = "idle;click:@option:Menus;idle;"
const FORMS = "idle;click:@option:Forms;idle;"
const TEXT = "idle;click:@option:Text;idle;"
const DOC = "idle;click:@option:Document;idle;"
const OVERLAYS = "idle;click:@option:Overlays;idle;"
const SHEET = "idle;click:@button:Show sheet;idle;"

def repeat-steps [step: string, n: int]: nothing -> string {
	1..$n
		| each { $step }
		| str join ";"
}

export def items [] {
	[
		{
			id: "SY-214"
			rule: "Popover menus aim-guard submenu opening: the pointer moving diagonally toward an open submenu does not switch the item"
			steps: ($MENUS + "click:@button:Actions;idle;hover:@menuitem:Invite users;idle;glide:@menuitem:Invite users>@menuitem:Email;idle;expect-state:@menuitem:Invite users|expanded;expect:menuitem \"Email\"")
			needs: "glide:a>b (pointer moves in steps, no button) is proposed"
		}
		{
			id: "SY-216"
			only: "mac"
			rule: "Menu bar stays usable while a modal sheet is open, with items disabled except those that apply (Quit, Hide, Window)"
			app: "sy-214"
			steps: ($SHEET + "expect-menu-item:File|New|disabled;expect-menu-item:App|Quit|enabled;expect-menu-item:App|Hide|enabled;expect-menu-item:Window|Minimize|enabled")
			needs: "dui does not disable menu items under a modal dialog"
		}
		{
			id: "SY-218"
			later: "Windows and Linux only; dui targets macOS for now"
			rule: "win/linux: menu bar is per-window, absent by default, Alt or F10 shows it and opens the first menu, mnemonics (&File) work"
			app: "sy-214"
			steps: "platform:windows;idle;expect-not:menuitem \"New\";tap:alt;idle;expect:menuitem \"New\";key:esc;key:f10;idle;expect:menuitem \"New\";key:esc;key:alt+h;expect:menuitem \"Help\""
		}
		{
			id: "SY-219"
			rule: "Changing the menu structure at runtime (add, remove, rename) updates the bar without flicker or closing an open menu unexpectedly"
			app: "sy-214"
			steps: "idle;menu:Tools;expect:menuitem \"Show more\";wait:1500;expect:menuitem \"Late item\";expect-visible:@menuitem:Show more"
		}
		{
			id: "SY-220"
			only: "mac"
			rule: "Menu items for the app display the localised names (Quit AppName), and the app name comes from the bundle, not the executable name"
			app: "sy-214"
			steps: "idle;expect-menu-item:App|About sy-214|enabled;expect-menu-item:App|Hide sy-214|enabled;expect-menu-item:App|Quit sy-214|enabled"
			needs: "the unbundled test binary has no bundle name, and the app menu is not built by the app"
		}
		{
			id: "SY-222"
			only: "mac"
			rule: "Emoji & Symbols item opens the system panel and inserts into the focused field (dictation is manual)"
			app: "sy-214"
			steps: "idle;click:@textbox:Notes;menu:Edit|Emoji & Symbols;panel-pick:😀;expect:value=\"😀\""
		}
		{
			id: "SY-230"
			rule: "Switching input source (ABC to Russian, Japanese, Arabic...) while the app runs is picked up on the next key event, no restart"
			app: "sy-214"
			steps: "idle;click:@textbox:Notes;input-source:Russian;keytext:q|й;expect:value=\"й\";input-source:ABC;keytext:q|q;expect:value=\"йq\""
			needs: "input-source: is proposed"
		}
		{
			id: "SY-231"
			rule: "Key events carry both a physical key (scancode or code) and a logical key (character after layout); each is used where it belongs"
			app: "sy-214"
			steps: "idle;click:@textbox:Notes;input-source:Russian;keytext:q|й;expect:value=\"й\";expect-last-key:code=KeyQ;expect-last-key:key=й"
			needs: "expect-last-key: is proposed"
		}
		{
			id: "SY-232"
			rule: "Shortcuts match letters by logical key on Latin layouts (Cmd-Z is the key labelled Z on AZERTY), and fall back to the physical position when the layout has no Latin letters (Cmd-C still copies in Russian)"
			steps: ($TEXT + "click:@textbox:Notes;input-source:French (AZERTY);type:abc;key:mod+z;expect-not:value=\"abc\";input-source:Russian;click:@textbox:Notes;paste:abc;key:mod+a;key:mod+c;expect-clip:abc")
			needs: "input-source: is proposed"
		}
		{
			id: "SY-233"
			rule: "Game-like or positional controls (WASD) use physical keys so they work on any layout"
			app: "sy-214"
			steps: "input-source:Russian;keydown:w;keyup:w;expect:Moved up;keydown:a;keyup:a;expect:Moved left"
			needs: "no WASD control in any example; input-source: is proposed"
		}
		{
			id: "SY-234"
			rule: "Shortcuts with punctuation (Cmd-[, Cmd-/, Cmd-+) work on layouts where the character needs Shift or sits elsewhere (German)"
			app: "sy-214"
			steps: "idle;click:@textbox:Notes;input-source:German;keytext:mod+shift+7|/;expect:Last: Help shortcut"
		}
		{
			id: "SY-235"
			rule: "Dead keys and compose sequences do not trigger shortcuts or emit stray events; the composed character reaches the text field only once"
			steps: ($FORMS + "click:@textbox:Name;input-source:French;dead:acute;key:e;expect:value=\"é\";expect-sel:@textbox:Name|2,2;expect-not:value=\"éé\"")
			needs: "input-source: and dead: are proposed"
		}
		{
			id: "SY-236"
			rule: "IME composition shows marked text at the caret and does not leak raw keys to shortcuts (candidate window placement is manual)"
			steps: ($FORMS + "click:@textbox:Name;compose:ni;expect-marked:@textbox:Name|ni;key:mod+a;expect-marked:@textbox:Name|ni;type:你;expect-marked:@textbox:Name|none;expect:value=\"你\"")
		}
		{
			id: "SY-237"
			rule: "Caps Lock as input source switch (CJK) is not intercepted as a Caps Lock key"
			manual: "On a Mac with a Japanese input source, enable Caps Lock as the input source switch in System Settings > Keyboard. Tap Caps Lock in a text field: the input source changes and the Caps Lock indicator does not turn on."
		}
		{
			id: "SY-238"
			rule: "Option-key characters (Opt-E then e for é) do not trigger Opt-modified shortcuts when the character is typing"
			app: "sy-214"
			steps: "click:@textbox:Notes;dead:acute;key:e;expect:value=\"é\";expect-sel:@textbox:Notes|2,2;expect-not:Last: Insert Accent"
			needs: "dead: is proposed (Option-E as a dead key, no shortcut match); the app binds Opt-E as a shortcut, and a plain key:alt+e fires it"
		}
		{
			id: "SY-239"
			rule: "Numpad keys and the same keys on the main row are distinguishable (key vs location) when needed"
			steps: ($FORMS + "click:@textbox:Name;key:kp1;expect-last-key:location=numpad;key:1;expect-last-key:location=standard")
			needs: "expect-last-key: and the kp1 key name are proposed"
		}
		{
			id: "SY-240"
			only: "mac"
			rule: "Secure input: password fields enable secure event input so other apps cannot keylog, and it is disabled on blur or when the field loses focus so it is never left on"
			steps: ($FORMS + "click:@password:Password;expect-secure-input:on;click:@textbox:Name;expect-secure-input:off;click:@password:Password;expect-secure-input:on;window:blur;expect-secure-input:off;window:focus")
		}
		{
			id: "SY-241"
			rule: "Password fields disable IME predictions, auto-correct and the emoji picker"
			steps: ($FORMS + "click:@password:Password;expect-attr:@password:Password|autocorrect=off;expect-attr:@password:Password|predictions=off")
			needs: "the expected attribute names are not defined in dui"
		}
		{
			id: "SY-242"
			rule: "Password text is hidden in accessibility values and not drawn in screenshots (screenshot part is manual)"
			steps: ($FORMS + "click:@password:Password;paste:hunter2;expect-sel:@password:Password|7,7;expect:password \"Password\";expect-not:hunter2")
		}
		{
			id: "SY-250"
			rule: "Copy writes plain text plus rich formats (RTF/HTML) from rich fields; plain fields write plain text only"
			steps: ($DOC + "tpl:@text:Rich text with mixed styles;key:mod+c;expect-pasteboard:public.html;expect-pasteboard:public.utf8-plain-text;click:@option:Text;idle;click:@textbox:Scratch;paste:plain;key:mod+a;key:mod+c;expect-pasteboard-not:public.html;expect-pasteboard:public.utf8-plain-text")
			needs: "dui writes plain text only"
		}
		{
			id: "SY-251"
			rule: "Paste negotiates the richest format the target accepts and falls back to plain text"
			steps: ($TEXT + "click:@textbox:Scratch;clip-html:<b>Ada</b> Lovelace;key:mod+v;expect:value=\"Ada Lovelace\";expect-not:value=\"<b>\"")
		}
		{
			id: "SY-253"
			only: "mac"
			rule: "Images on the clipboard (PNG/TIFF) can be read from the clipboard in a format they can decode"
			steps: ($TEXT + "clip-image:examples/gallery/assets/landscape.png;expect-pasteboard:public.png;expect-pasteboard:public.tiff")
			needs: "clip-image: is proposed"
		}
		{
			id: "SY-254"
			rule: "File copies from Finder appear as file URLs; paste yields the list of files (multiple)"
			steps: ($TEXT + "clip-files:examples/gallery/assets/landscape.png|examples/gallery/assets/portrait.png;expect-pasteboard:public.file-url;click:@textbox:Scratch;key:mod+v;expect-files:2|landscape.png|portrait.png")
			needs: "clip-files: and expect-files: are proposed; paths with spaces and NFC/NFD names are not covered yet"
		}
		{
			id: "SY-255"
			rule: "The clipboard change count is used to detect changes; an unchanged count means no re-read"
			app: "sy-214-doc"
			steps: "clip:one;wait:300;expect-clip-reads:1;wait:800;expect-clip-reads:1;clip:two;wait:300;expect-clip-changes:2"
			needs: "dui has no clipboard watch API; expect-clip-reads: and expect-clip-changes: are proposed"
		}
		{
			id: "SY-256"
			rule: "Clipboard watchers share a single watch, do no reads when no one listens, and stop at shutdown"
			app: "sy-214"
			steps: "expect-clip-reads:0;clip:a;wait:800;expect-clip-reads:0;platform:mac;key:cmd+q;expect-app:quit"
			needs: "dui has no clipboard watch API; expect-clip-reads: is proposed"
		}
		{
			id: "SY-257"
			rule: "Reading and writing the clipboard from within a clipboard-change callback does not re-enter or deadlock"
			app: "sy-214"
			steps: "clip:first;wait:500;expect-app:running;click:@button:Ping;expect:Last: Ping"
			needs: "dui has no clipboard watch API; the app has no watcher, so this checks only that the app stays responsive"
		}
		{
			id: "SY-258"
			rule: "A watcher registered before the app is ready starts afterwards and gets no lost change"
			app: "sy-214-doc"
			steps: "clip-other:early;wait:500;expect-clip-changes:1"
			needs: "dui has no clipboard watch API; clip-other: is proposed"
		}
		{
			id: "SY-259"
			rule: "Clipboard changes made by the app itself are marked and can be ignored"
			app: "sy-214-doc"
			steps: "idle;click:@textbox:Notes;paste:mine;key:mod+a;key:mod+c;wait:300;expect-clip-own:1;expect-clip-changes:0"
			needs: "expect-clip-own: is proposed"
		}
		{
			id: "SY-260"
			rule: "Lazy (promised) clipboard data uses a provider called when pasted, and provider failures yield empty data, not a crash"
			steps: ($TEXT + "click:@textbox:Notes;paste:lazy;key:mod+a;key:mod+c;expect-clip-provider:0;expect-clip:lazy;expect-clip-provider:1;clip-fail-provider:on;click:@textbox:Notes;key:mod+a;key:mod+c;click:@textbox:Scratch;key:mod+v;expect-clip-provider:1;expect-not:textbox \"Scratch\" value=\"lazy\";clip-fail-provider:off")
		}
		{
			id: "SY-261"
			rule: "When another app takes the clipboard, the provider is released and no stale data is served"
			steps: ($TEXT + "click:@textbox:Scratch;paste:promised;key:mod+a;key:mod+c;clip-other:theirs;wait:300;expect-clip:theirs;expect-clip-provider:0")
		}
		{
			id: "SY-262"
			rule: "A failed write does not clear the existing clipboard content"
			steps: ($TEXT + "clip:keep;clip-fail:on;click:@textbox:Scratch;paste:x;key:mod+a;key:mod+c;clip-fail:off;expect-clip:keep")
			needs: "clip-fail:on|off is proposed"
		}
		{
			id: "SY-263"
			rule: "Concealed write for password managers hides it from clipboard history, and a subsequent ordinary write drops the mark"
			manual: "Conflicts with TP-189 and TK-144: as in NSSecureTextField, Copy in a password field writes nothing, so the field can't be the concealed writer. With a password manager, copy a password: the clipboard has org.nspasteboard.ConcealedType and clipboard history apps skip it. Copy ordinary text afterwards: the mark is gone."
		}
		{
			id: "SY-264"
			rule: "Copying from a password field is disabled, or marked concealed"
			steps: ($FORMS + "click:@password:Password;paste:hunter2;key:mod+a;key:mod+c;expect-clip-safe:hunter2")
			needs: "expect-clip-safe: is proposed (passes when the clipboard lacks the text or is marked concealed)"
		}
		{
			id: "SY-265"
			only: "mac"
			rule: "Clipboard content persists after the app quits (promised data is resolved on quit before exit)"
			app: "sy-214"
			steps: "click:@textbox:Notes;paste:persisted;key:mod+a;key:mod+c;key:cmd+q;expect-app:quit;expect-clip-persisted:persisted"
			needs: "expect-clip-persisted: is checked by the harness after exit"
		}
		{
			id: "SY-266"
			rule: "macOS 15.4+ paste privacy prompt: programmatic reads without a user paste gesture are avoided, so no allow-paste alert appears"
			manual: "On macOS 15.4 or later, launch the app with a clipboard holding text from another app, and wait a few seconds without pressing paste. No Allow Paste alert may appear. Then press Cmd-V in a field: the alert may appear once, and the paste works after allowing it."
		}
		{
			id: "SY-267"
			rule: "Universal Clipboard from iPhone pastes with a slight delay without blocking the UI"
			manual: "With an iPhone signed in to the same Apple ID and Universal Clipboard on, copy a photo or text on the iPhone. On the Mac, press Cmd-V in a text field and a picture or text appears a moment later while the window keeps repainting and scrolling."
		}
		{
			id: "SY-268"
			rule: "Large clipboard payloads (100 MB text) do not hang the UI"
			steps: ($TEXT + "clip-size:100MB;click:@textbox:Scratch;frames:mark;key:mod+v;idle;expect-sel:@textbox:Scratch|32767,32767;expect-frame-ms:1500;click:@option:Forms;idle;expect:heading \"Forms\"")
			needs: "clip-size: is proposed"
		}
		{
			id: "SY-269"
			only: "mac"
			rule: "Drag and drop: dragging text out of the app into another app provides the right pasteboard types and a drag image"
			steps: ($TEXT + "click:@textbox:Notes;paste:drag me;key:mod+a;drag-out:@textbox:Notes^+10>desktop;expect-drag-types:public.utf8-plain-text;expect-drag-image:shown")
		}
		{
			id: "SY-270"
			only: "mac"
			rule: "Drop targets highlight on hover, accept or reject by type, show the copy cursor when Option is held, and accept spring-loading on delay"
			app: "sy-214"
			steps: "drag-over:text|@textbox:Notes;expect-state:@textbox:Notes|dropping;drag-leave;drag-over:file|@textbox:Notes;expect-drop-cursor:none;drag-leave;hold:alt;drag-over:text|@textbox:Notes;expect-drop-cursor:copy;hold:;drag-leave"
		}
		{
			id: "SY-271"
			rule: "Dropping files on the window delivers all paths and the drop position; folders and packages are treated as items"
			app: "sy-214"
			steps: "drop-files:examples/gallery/assets/landscape.png|examples/gallery/assets/portrait.png@window;expect:Last: Drop 2"
			needs: "dui has no file drop API; drop-files: is proposed; the app needs a drop-reading API to set Last"
		}
		{
			id: "SY-272"
			rule: "Drag from the app to another window with a different scale factor keeps the drag image correct"
			manual: "Use two displays with different scale factors (for example a Retina display and an external 1x display). Drag a text selection from the window on one display onto the other display. The drag image must stay sharp and the right size on both displays."
		}
		{
			id: "SY-273"
			only: "mac"
			rule: "Escape during a drag cancels it, and the source gets an end event with no operation"
			steps: ($TEXT + "click:@textbox:Notes;paste:dragme;key:mod+a;dragesc:@textbox:Notes^+10>@textbox:Right to left;expect-drag-end:none;expect:value=\"dragme\"")
		}
		{
			id: "SY-274"
			only: "mac"
			rule: "Drag begins only after a movement threshold, so ordinary clicks do not start drags"
			steps: ($TEXT + "click:@textbox:Notes;paste:abc;key:mod+a;drag:@textbox:Notes^+10>@textbox:Notes^+12;expect-drag:none;expect:value=\"abc\"")
		}
		{
			id: "SY-275"
			rule: "Drag and drop works across Spaces and full screen windows, with the Space switching after a delay hover"
			manual: "Put two windows of the app on different Spaces (or one in full screen). Drag a file from Finder over the app window on the other Space and hover there. The Space switches after a short delay and the drop works in the target window."
		}
		{
			id: "SY-276"
			rule: "Promised files (Photos, Mail attachments) are received via file promise and copied to a destination"
			manual: "Drag a photo from the Photos app, or an attachment from Mail, into a Finder folder and into the app window. The file is copied to the destination once the drop completes, and the app receives it with its real file name."
		}
		{
			id: "SY-280"
			only: "mac"
			rule: "Open and Save panels are native sheets for the window, and remember the last directory"
			app: "sy-214"
			steps: "click:@button:Choose file;idle;expect-panel:sheet;panel-cancel;expect-panel:none"
			needs: "dui has no file dialog; expect-panel: and panel-cancel are proposed"
		}
		{
			id: "SY-281"
			only: "mac"
			rule: "File dialogs support type filters, multiple selection, directory selection, a default name, and an accessory view; cancelling returns without error"
			app: "sy-214"
			steps: "click:@button:Choose file;idle;expect-panel:sheet;expect-panel-option:multiple=on;expect-panel-option:filter=txt;panel-pick:tests/behaviours/apps/sy-214/pick.txt;idle;expect:Chosen: 1;expect:Last: Choose file;click:@button:Choose file;idle;panel-cancel;expect-not:Error"
		}
		{
			id: "SY-282"
			only: "mac"
			rule: "The dialogs keep the app responsive: the event loop keeps running and the window repaints while the panel is open"
			clock: "real"
			app: "sy-214"
			steps: "click:@button:Choose file;idle;expect-panel:sheet;frames:mark;wait:500;expect-frames:5..200;panel-cancel"
			needs: "expect-panel: and panel-cancel are proposed"
		}
		{
			id: "SY-283"
			rule: "A dialog opened while the window is closing or the app is quitting does not crash"
			app: "sy-214"
			steps: "click:@button:Choose file;platform:mac;key:cmd+q;expect-app:quit"
		}
		{
			id: "SY-284"
			only: "mac"
			rule: "Dragging a file onto the Dock icon opens it (application:openFiles:), also when the app is not yet running"
			app: "sy-214"
			steps: "dock:drop|examples/gallery/assets/portrait.png;expect-processes:1;expect:Last: Open"
			needs: "dock:drop| is proposed; the not-running case needs a launch-time drop"
		}
		{
			id: "SY-285"
			only: "mac"
			rule: "Double-clicking a file associated with the app opens it in the running instance, not a second one; multiple files open together"
			app: "sy-214"
			steps: "open-file:examples/gallery/assets/portrait.png|examples/gallery/assets/landscape.png;expect-processes:1;expect-windows:1;expect:Last: Open"
			needs: "open-file: and expect-processes: are proposed"
		}
		{
			id: "SY-286"
			rule: "Open With and default app registration come from the bundle's document types (CFBundleDocumentTypes)"
			app: "sy-214"
			bundle: true
			# The default app for .txt is the user's choice, so the default check uses the bundle's own type.
			steps: "expect-open-with:.txt;expect-default-app:.sy214"
		}
		{
			id: "SY-287"
			only: "mac"
			rule: "Custom URL schemes open the app and deliver the URL to a handler"
			app: "sy-214"
			steps: "open-url:sy-214://open/main;expect:Last: URL"
			needs: "open-url: is proposed; dui has no URL handler API"
		}
		{
			id: "SY-290"
			only: "mac"
			rule: "The document-edited dot shows in the close button when there are unsaved changes, and clears on save"
			app: "sy-214-doc"
			steps: "click:@textbox:Notes;paste:x;expect-edited:on;click:@button:Save;expect-edited:off"
			needs: "expect-edited: is proposed (NSWindow isDocumentEdited)"
		}
		{
			id: "SY-291"
			rule: "Closing a dirty document prompts Save, Don't Save or Cancel as a sheet"
			app: "sy-214-doc"
			steps: "click:@textbox:Notes;paste:x;platform:mac;key:cmd+w;expect:Save changes?;expect:Don't Save;expect:Cancel;click:@button:Cancel;expect-not:Save changes?;window:close;wait:300;expect-app:running;expect:Save changes?;click:@button:Cancel;expect-not:Save changes?;platform:linux;window:close;expect:Save changes?;expect:Don't Save;click:@button:Cancel;expect-not:Save changes?;expect-app:running"
			needs: "dui has no close interception; the sheet wording is the expected text"
		}
		{
			id: "SY-296"
			rule: "The proxy icon drags a file reference into other apps and Cmd-click shows the path popup"
			manual: "Open a saved document. Drag the proxy icon in the title bar into a Finder folder and check a file reference is made. Then Cmd-click the title and check the path popup lists the folders down to the file."
		}
		{
			id: "SY-297"
			only: "mac"
			rule: "Relaunch restores windows and unsaved content, including after a force quit where promised"
			app: "sy-214-doc"
			steps: "open-file:build/behaviours/sy-214-doc-state.txt;click:@textbox:Notes;paste:kept;relaunch;idle;expect:value=\"kept\";expect-window-state:normal;kill;idle;expect:value=\"kept\""
			needs: "open-file: and kill are proposed"
		}
		{
			id: "SY-298"
			rule: "The app quits cleanly on Cmd-Q, Dock > Quit, logout and shutdown (applicationShouldTerminate), and cancels shutdown only if truly needed"
			app: "sy-214"
			steps: "platform:mac;key:cmd+q;expect-app:quit"
		}
		{
			id: "SY-299"
			only: "mac"
			rule: "On logout or shutdown, the app saves state quickly and does not hold up the system"
			app: "sy-214"
			steps: "click:@textbox:Notes;paste:state;system:shutdown;expect-app:quit"
			needs: "system:shutdown is proposed"
		}
		{
			id: "SY-301"
			only: "mac"
			rule: "Hide (Cmd-H) hides windows and keeps state; unhiding shows them in prior order and key window"
			app: "sy-214"
			steps: "key:cmd+h;expect-window-state:hidden;app:show;expect-window-state:normal;expect-key-window"
			needs: "expect-key-window is proposed"
		}
		{
			id: "SY-302"
			only: "mac"
			rule: "App activation via Dock click, Cmd-Tab, URL or notification brings the right window forward, un-minimises it"
			app: "sy-214"
			steps: "window:minimize;expect-window-state:minimized;dock:reopen;expect-window-state:normal;expect-key-window;window:minimize;expect-window-state:minimized;open-url:sy-214://show;expect-window-state:normal"
			needs: "open-url: is proposed; expect-key-window is proposed"
		}
		{
			id: "SY-330"
			rule: "Closing a window during a frame, event callback or animation does not crash or leave dangling references"
			steps: ($OVERLAYS + "click:@button:Edit profile;window:close;expect-app:quit")
		}
		{
			id: "SY-331"
			rule: "Rapid appearance switching (10 times quick) does not leak textures or crash"
			steps: ($FORMS + "textures-mark:base;" + (repeat-steps "prefers-dark:on;prefers-dark:off" 10) + ";wait:500;expect-textures:base")
			needs: "textures-mark: and expect-textures: are proposed"
		}
		{
			id: "SY-332"
			rule: "Changing displays or scale during a drag, resize or full screen transition keeps state valid"
			steps: ($FORMS + "drag:@textbox:Name>@textbox:Email;display:scale=2;window:fullscreen;display:scale=1;window:windowed;idle;expect-visible:@textbox:Name;expect-visible:@button:Submit")
		}
		{
			id: "SY-333"
			rule: "Every OS notification handler runs on the main thread and does nothing if the app is shutting down"
			app: "sy-214"
			steps: "click:@button:Ping;wait:300;expect-app:running;platform:mac;key:cmd+q;expect-app:quit"
			needs: "dui has no notification handler; Cmd-Q is needed while a notification is in flight"
		}
		{
			id: "SY-334"
			rule: "The app survives with no display attached (headless sleep) and re-attaches on display connection"
			app: "sy-214"
			steps: "click:@button:Ping;display:attach=off;wait:1000;expect-app:running;display:attach=on;wait:1000;expect-app:running;expect:Last: Ping"
		}
		{
			id: "SY-335"
			only: "mac"
			rule: "Missing or denied permissions (files, screen capture, accessibility) produce an explanation, not a silent failure or crash"
			app: "sy-214"
			steps: "permission:files=deny;click:@button:Choose file;idle;expect:Permission needed: sy-214 is not allowed to open files"
		}
		{
			id: "SY-336"
			rule: "An app that watches quit_requested is asked on Cmd-Q instead of quitting, and quits when it calls quit"
			app: "sy-336"
			steps: "idle;platform:mac;key:cmd+q;idle;expect:Asked to quit: 1;expect-app:running;platform:linux;window:close;idle;expect:Asked to quit: 2;expect-app:running;platform:mac;click:@button:Quit now;idle;wait:300;expect-app:quit"
		}
		{
			id: "SY-337"
			only: "mac"
			rule: "The Quit menu item, Dock > Quit and logout ask an app that watches quit_requested too"
			app: "sy-336"
			steps: "idle;menu:App|Quit sy-336;idle;expect:Asked to quit: 1;system:logout;idle;expect:Asked to quit: 2;expect-app:running"
		}
		{
			id: "SY-338"
			rule: "Images on the clipboard read and write through dui: PNG and TIFF from other apps, PNG from the app"
			app: "sy-336"
			steps: "idle;expect:Clipboard image: none;clip-image:examples/gallery/assets/landscape.png;idle;expect:Clipboard image: image/png;clip-other:plain;idle;click:@button:Copy image;idle;expect-pasteboard:public.png;expect:Clipboard image: image/png"
		}
	]
}
