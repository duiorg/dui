#+build !darwin
package bench

HAS_INSTRUCTIONS :: false

instructions :: proc() -> u64 {
	return 0
}
