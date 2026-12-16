package vopr

// Our own generator (splitmix64), so a new Odin release can't change what a seed means.
Rng :: struct {
	state: u64,
}

rng_next :: proc(rng: ^Rng) -> u64 {
	rng.state += 0x9e3779b97f4a7c15
	z := rng.state
	z = (z ~ (z >> 30)) * 0xbf58476d1ce4e5b9
	z = (z ~ (z >> 27)) * 0x94d049bb133111eb
	return z ~ (z >> 31)
}

// 0 ..< count
rng_below :: proc(rng: ^Rng, count: int) -> int {
	if count <= 1 do return 0
	return int(rng_next(rng) % u64(count))
}

// lo ..= hi
rng_range :: proc(rng: ^Rng, lo, hi: int) -> int {
	return lo + rng_below(rng, hi - lo + 1)
}

rng_chance :: proc(rng: ^Rng, percent: int) -> bool {
	return rng_below(rng, 100) < percent
}

rng_pick :: proc(rng: ^Rng, choices: []$T) -> T {
	return choices[rng_below(rng, len(choices))]
}

rng_weighted :: proc(rng: ^Rng, weights: []int) -> int {
	total := 0
	for weight in weights do total += weight

	at := rng_below(rng, total)
	for weight, i in weights {
		if at < weight do return i
		at -= weight
	}
	return 0
}
