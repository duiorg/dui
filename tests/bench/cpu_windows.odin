package bench

import win "core:sys/windows"

cpu_ms :: proc() -> f64 {
	created, exited, kernel, user: win.FILETIME
	win.GetProcessTimes(win.GetCurrentProcess(), &created, &exited, &kernel, &user)
	// In units of 100 ns.
	kernel_ticks := u64(kernel.dwHighDateTime) << 32 | u64(kernel.dwLowDateTime)
	user_ticks := u64(user.dwHighDateTime) << 32 | u64(user.dwLowDateTime)
	return f64(kernel_ticks + user_ticks) / 10_000
}
