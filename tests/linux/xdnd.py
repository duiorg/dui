#!/usr/bin/env python3
# Drops files on an X window as another app's drag would, over XDND: enter, position, drop, then
# serves text/uri-list when the target asks. Usage: xdnd.py WINDOW ROOT_X ROOT_Y PATH...
# Prints what the target answered; exits 1 if it didn't accept or finish.
import sys
import time

from Xlib import X, Xatom, display
from Xlib.protocol import event

target_id, x, y = int(sys.argv[1], 0), int(sys.argv[2]), int(sys.argv[3])
uris = "".join(f"file://{p}\r\n" for p in sys.argv[4:]).encode()

d = display.Display()
atom = lambda name: d.intern_atom(name)
root = d.screen().root
source = root.create_window(0, 0, 1, 1, 0, X.CopyFromParent)
target = d.create_resource_object("window", target_id)
uri_list = atom("text/uri-list")
selection = atom("XdndSelection")
source.set_selection_owner(selection, X.CurrentTime)


def send(name, data):
    msg = event.ClientMessage(window=target, client_type=atom(name), data=(32, data))
    target.send_event(msg)
    d.flush()


def wait(name, seconds=5):
    want = atom(name)
    end = time.time() + seconds
    while time.time() < end:
        while d.pending_events():
            ev = d.next_event()
            if ev.type == X.SelectionRequest:
                serve(ev)
            elif ev.type == X.ClientMessage and ev.client_type == want:
                return ev
        time.sleep(0.01)
    return None


def serve(req):
    if req.target == uri_list:
        req.requestor.change_property(req.property, uri_list, 8, uris)
        prop = req.property
    else:
        prop = X.NONE
    note = event.SelectionNotify(time=req.time, requestor=req.requestor, selection=req.selection, target=req.target, property=prop)
    req.requestor.send_event(note)
    d.flush()


send("XdndEnter", [source.id, 5 << 24, uri_list, 0, 0])
send("XdndPosition", [source.id, 0, (x << 16) | y, X.CurrentTime, atom("XdndActionCopy")])
status = wait("XdndStatus")
accepted = status is not None and status.data[1][1] & 1 == 1
print("status:", "accepted" if accepted else ("refused" if status else "none"))
if not accepted:
    send("XdndLeave", [source.id, 0, 0, 0, 0])
    sys.exit(1)
send("XdndDrop", [source.id, 0, X.CurrentTime, 0, 0])
finished = wait("XdndFinished")
print("finished:", "yes" if finished else "no")
sys.exit(0 if finished else 1)
