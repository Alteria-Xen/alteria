## Mulberry32: a small seeded random number generator.
## Both online players run the same seed, so every coin flip and dodge roll matches.
## It gives exactly the same numbers as the web version's generator.
class_name Mulberry32
extends RefCounted

const MASK := 0xFFFFFFFF
var state: int


func _init(seed: int = 0) -> void:
	if seed == 0:
		seed = randi()
	state = seed & MASK


static func _imul(x: int, y: int) -> int:
	x &= MASK
	y &= MASK
	return (x * (y & 0xFFFF) + (((x * (y >> 16)) & 0xFFFF) << 16)) & MASK


## A number from 0 (inclusive) to 1 (exclusive).
func randf() -> float:
	state = (state + 0x6D2B79F5) & MASK
	var a := state
	var t := _imul(a ^ (a >> 15), 1 | a)
	t = ((t + _imul(t ^ (t >> 7), 61 | t)) & MASK) ^ t
	return float((t ^ (t >> 14)) & MASK) / 4294967296.0
