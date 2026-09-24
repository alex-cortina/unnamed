class_name SeededRng
extends RefCounted
## mulberry32, bit-exact with the sketch's `seeded()` so the procedural textures come out identical.

const MASK := 0xFFFFFFFF

var _a: int


func _init(seed_value: int) -> void:
	_a = seed_value & MASK


## Math.imul on unsigned 32-bit values (split so the product never overflows 64 bits).
static func _imul(x: int, y: int) -> int:
	var xl := x & 0xFFFF
	var xh := (x >> 16) & 0xFFFF
	var yl := y & 0xFFFF
	var yh := (y >> 16) & 0xFFFF
	return (xl * yl + (((xh * yl + xl * yh) & 0xFFFF) << 16)) & MASK


func next() -> float:
	_a = (_a + 0x6d2b79f5) & MASK
	var t := _imul(_a ^ (_a >> 15), 1 | _a)
	t = ((t + _imul(t ^ (t >> 7), 61 | t)) & MASK) ^ t
	return float((t ^ (t >> 14)) & MASK) / 4294967296.0
