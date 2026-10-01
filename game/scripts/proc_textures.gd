class_name ProcTextures
extends RefCounted
## Procedural chunky pixel textures, ported 1:1 from the sketch (same seeds, same RNG call order): the fireball's
## scorch mark and the desert's sand and rock. (The painted yard's and the old body's are in archive/painted-yard.)
## Pixmaps hold float32 channels 0..255 like the sketch's Float32Array; conversion to bytes
## rounds and clamps the way a canvas ImageData does.


class Pixmap:
	var w: int
	var h: int
	var d: PackedFloat32Array

	func _init(width: int, height: int) -> void:
		w = width
		h = height
		d = PackedFloat32Array()
		d.resize(w * h * 4)
		d.fill(255.0)

	func index(x: int, y: int) -> int:
		return (posmod(y, h) * w + posmod(x, w)) * 4

	func set_px(x: int, y: int, r: float, g: float, b: float, a: float = 255.0) -> void:
		var i := index(x, y)
		d[i] = r
		d[i + 1] = g
		d[i + 2] = b
		d[i + 3] = a

	func set_alpha(x: int, y: int, a: float) -> void:
		d[index(x, y) + 3] = a

	func mul_px(x: int, y: int, fr: float, fg: float = -1.0, fb: float = -1.0) -> void:
		if fg < 0.0:
			fg = fr
		if fb < 0.0:
			fb = fr
		var i := index(x, y)
		d[i] *= fr
		d[i + 1] *= fg
		d[i + 2] *= fb

	func to_texture() -> ImageTexture:
		var bytes := PackedByteArray()
		bytes.resize(d.size())
		for i in d.size():
			bytes[i] = _to_byte(d[i])
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)

	## Uint8ClampedArray conversion: clamp, round half to even.
	static func _to_byte(v: float) -> int:
		if v <= 0.0:
			return 0
		if v >= 255.0:
			return 255
		var f := floorf(v)
		var frac := v - f
		var n := int(f)
		if frac > 0.5 or (frac == 0.5 and n % 2 == 1):
			n += 1
		return n


## Tileable value noise sampler over a size x size image.
class TileNoise:
	var size: int
	var cells: int
	var g: PackedFloat32Array

	func _init(image_size: int, cell_count: int, r: SeededRng) -> void:
		size = image_size
		cells = cell_count
		g = PackedFloat32Array()
		g.resize(cells * cells)
		for i in cells * cells:
			g[i] = r.next()

	func _at(ix: int, iy: int) -> float:
		return g[posmod(iy, cells) * cells + posmod(ix, cells)]

	func sample(x: float, y: float) -> float:
		var fx := (x / size) * cells
		var fy := (y / size) * cells
		var x0 := int(floorf(fx))
		var y0 := int(floorf(fy))
		var tx := fx - x0
		var ty := fy - y0
		tx = tx * tx * (3.0 - 2.0 * tx)
		ty = ty * ty * (3.0 - 2.0 * ty)
		return lerpf(lerpf(_at(x0, y0), _at(x0 + 1, y0), tx), lerpf(_at(x0, y0 + 1), _at(x0 + 1, y0 + 1), tx), ty)


static func scorch() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(11)
	var edge := PackedFloat64Array()
	for _i in 16:
		edge.append(r.next())
	for y in s:
		for x in s:
			var dx := ((x + 0.5) / s) * 2.0 - 1.0
			var dy := ((y + 0.5) / s) * 2.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var af := (atan2(dy, dx) / TAU + 0.5) * 16.0
			var i0 := int(floorf(af)) % 16
			var f := af - floorf(af)
			var n := lerpf(edge[i0], edge[(i0 + 1) % 16], f * f * (3.0 - 2.0 * f))
			var r_edge := 0.5 + 0.4 * n
			var a := clampf((r_edge - d) / 0.3, 0.0, 1.0)
			a = a * (0.75 + 0.25 * r.next())
			a = roundf(a * 5.0) / 5.0  # chunky alpha steps
			pm.set_px(x, y, 255, 255, 255, a * 255.0)
	return pm.to_texture()


## Desert sand (desert.gd): warm grains, soft wavy wind ripples in patches, a few pebbles. Tiles.
static func sand() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(45)
	var patches := TileNoise.new(s, 4, r)
	var bend := TileNoise.new(s, 3, r)
	var calm := TileNoise.new(s, 2, r)
	for y in s:
		for x in s:
			var k := 0.92 + patches.sample(x, y) * 0.08 + r.next() * 0.1
			# ripples: 6 wavy bands down the tile, a dark trough under each crest, fading out in calm patches
			var ph := (y + bend.sample(x, y) * 22.0) / s * 6.0 * TAU
			var v := sin(ph)
			var strength := clampf(calm.sample(x, y) * 2.0 - 0.4, 0.0, 1.0)
			if v > 0.8:
				k *= 1.0 + 0.04 * strength
			elif v < -0.6 and cos(ph) > 0.0:
				k *= 1.0 - 0.07 * strength
			pm.set_px(x, y, 198.0 * k, 164.0 * k, 118.0 * k)
	for _i in 34:
		var x := int(floorf(r.next() * s))
		var y := int(floorf(r.next() * s))
		if r.next() < 0.5:
			pm.mul_px(x, y, 0.68, 0.64, 0.6)  # dark pebble
		else:
			pm.mul_px(x, y, 1.12, 1.1, 1.08)  # bright grain
	return pm.to_texture()


## Weathered desert rock (desert.gd): chunky blotches in a few flat tones, dark pits. Tiles.
static func desert_rock() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(52)
	var n1 := TileNoise.new(s, 4, r)
	var n2 := TileNoise.new(s, 8, r)
	for y in s:
		for x in s:
			var v := n1.sample(x, y) * 0.6 + n2.sample(x, y) * 0.4
			var k := 0.72 + roundf(v * 4.0) / 4.0 * 0.4 + r.next() * 0.08  # stepped tones
			var warm := 1.0 + (n2.sample(x + 17.0, y + 9.0) - 0.5) * 0.12
			pm.set_px(x, y, 160.0 * k * warm, 132.0 * k, 106.0 * k / warm)
	for _i in 60:
		pm.mul_px(int(floorf(r.next() * s)), int(floorf(r.next() * s)), 0.62)
	return pm.to_texture()
