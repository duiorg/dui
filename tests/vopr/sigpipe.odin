#+build !windows
package vopr

import "core:sys/posix"

// A failed seed ends its worker, and writing to one that has gone must not end the soak too.
@(init)
sigpipe_ignore :: proc "contextless" () {
	posix.signal(.SIGPIPE, auto_cast posix.SIG_IGN)
}
