class_name U
extends RefCounted
## Small math helpers shared by every system (ported 1:1 from the web sketch).


static func damp(a: float, b: float, rate: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-rate * dt))


static func rand(a: float = 0.0, b: float = 1.0) -> float:
	return a + (b - a) * randf()


static func ease_out_cubic(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


static func ease_out_quad(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


static func ease_in_quad(t: float) -> float:
	return t * t


static func ease_in_out_quad(t: float) -> float:
	return 2.0 * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0


## Smooth pseudo-random wobble in roughly [-1, 1].
static func flicker(t: float, s: float) -> float:
	return sin(t * 9.3 + s) * 0.5 + sin(t * 15.7 + s * 1.7) * 0.3 + sin(t * 27.1 + s * 2.9) * 0.2


static func random_unit() -> Vector3:
	var u := rand(-1.0, 1.0)
	var th := rand(0.0, TAU)
	var r := sqrt(1.0 - u * u)
	return Vector3(r * cos(th), u, r * sin(th))


static func angle_damp(a: float, b: float, rate: float, dt: float) -> float:
	var d := fposmod(b - a + PI, TAU) - PI
	return a + d * (1.0 - exp(-rate * dt))


## Three.js-style sRGB hex color converted to linear (what Three uses internally).
static func lin(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff).srgb_to_linear()
