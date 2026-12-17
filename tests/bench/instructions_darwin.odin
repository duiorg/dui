package bench

import "core:sys/posix"

foreign import system "system:System"

HAS_INSTRUCTIONS :: true

RUSAGE_INFO_V4 :: 4
// ri_instructions in rusage_info_v4, counted in u64s after the 16 bytes of ri_uuid.
INSTRUCTIONS_FIELD :: 29

Rusage_Info :: struct {
	uuid:   [16]u8,
	fields: [40]u64,
}

@(default_calling_convention = "c")
foreign system {
	proc_pid_rusage :: proc(pid: posix.pid_t, flavor: i32, buffer: ^Rusage_Info) -> i32 ---
}

// Instructions the process retired: unlike time, barely changed by what else the machine runs.
instructions :: proc() -> u64 {
	info: Rusage_Info
	if proc_pid_rusage(posix.getpid(), RUSAGE_INFO_V4, &info) != 0 do return 0

	return info.fields[INSTRUCTIONS_FIELD]
}
