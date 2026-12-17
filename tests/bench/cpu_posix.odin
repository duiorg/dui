#+build !windows
package bench

import "core:sys/posix"

cpu_ms :: proc() -> f64 {
	usage: posix.rusage
	posix.getrusage(.SELF, &usage)
	seconds := f64(usage.ru_utime.tv_sec) + f64(usage.ru_stime.tv_sec)
	return seconds * 1000 + f64(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1000
}
