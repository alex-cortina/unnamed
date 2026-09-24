class_name ProcTextures
extends RefCounted
## Procedural chunky pixel textures, ported 1:1 from the sketch (same seeds, same RNG call order).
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


static func stone_floor() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(7)
	var rows: Array[int] = [15, 17, 16, 16]
	var y0 := 0
	for rh in rows:
		var x := int(floorf(r.next() * s))
		var x_end := x + s
		while x < x_end:
			var w := 13 + int(floorf(r.next() * 12))
			if x_end - (x + w) < 10:
				w = x_end - x
			var tone := 0.78 + r.next() * 0.36
			var warm := r.next() * 0.1 - 0.05
			var base := Vector3(104.0 * tone * (1.0 + warm), 98.0 * tone, 90.0 * tone * (1.0 - warm))
			for j in rh:
				for i in w:
					var px := x + i
					var py := y0 + j
					if i == 0 or j == 0:
						pm.set_px(px, py, 26, 24, 23)
						continue
					var k := 0.86 + r.next() * 0.24
					if i == 1 or j == 1:
						k *= 1.12
					if i == w - 1 or j == rh - 1:
						k *= 0.78
					pm.set_px(px, py, base.x * k, base.y * k, base.z * k)
			x += w
		y0 += rh
	# cracks
	for _c in 7:
		var x := int(floorf(r.next() * s))
		var y := int(floorf(r.next() * s))
		var dx := 1 if r.next() < 0.5 else -1
		var length := 5 + int(floorf(r.next() * 10))
		for _s in length:
			pm.mul_px(x, y, 0.5)
			if r.next() < 0.6:
				x += dx
			else:
				y += 1 if r.next() < 0.5 else -1
			if r.next() < 0.12:
				dx = -dx
	# grime and faint moss blotches
	for _b in 16:
		var cx := r.next() * s
		var cy := r.next() * s
		var rad := 2.0 + r.next() * 4.0
		var moss := r.next() < 0.3
		var yy := -rad
		while yy <= rad:
			var xx := -rad
			while xx <= rad:
				if xx * xx + yy * yy < rad * rad and r.next() < 0.65:
					if moss:
						pm.mul_px(int(floorf(cx + xx)), int(floorf(cy + yy)), 0.82, 0.92, 0.76)
					else:
						pm.mul_px(int(floorf(cx + xx)), int(floorf(cy + yy)), 0.8)
				xx += 1.0
			yy += 1.0
	return pm.to_texture()


static func stone_wall() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(21)
	var row_h := 16
	for row in 4:
		var y0 := row * row_h
		var x := (row % 2) * 16 + int(floorf(r.next() * 6))
		var w1 := 26 + int(floorf(r.next() * 12))
		var widths: Array[int] = [w1, s - w1]
		for w in widths:
			var tone := 0.75 + r.next() * 0.35
			var cool := r.next() * 0.08
			var base := Vector3(92.0 * tone, 90.0 * tone, 94.0 * tone * (1.0 + cool))
			for j in row_h:
				for i in w:
					var px := x + i
					var py := y0 + j
					if i == 0 or j == 0:
						pm.set_px(px, py, 20, 19, 20)
						continue
					var k := 0.85 + r.next() * 0.25
					if j == 1:
						k *= 1.15
					if i == 1:
						k *= 1.06
					if j == row_h - 1 or i == w - 1:
						k *= 0.72
					# chipped corners
					var corner := (i < 3 or i > w - 4) and (j < 3 or j > row_h - 4)
					if corner and r.next() < 0.45:
						k *= 0.45
					pm.set_px(px, py, base.x * k, base.y * k, base.z * k)
			x += w
	for _c in 6:
		var x := int(floorf(r.next() * s))
		var y := int(floorf(r.next() * s))
		var step := 0
		while step < 6.0 + r.next() * 6.0:  # the sketch re-rolls this bound every iteration
			pm.mul_px(x, y, 0.55)
			if r.next() < 0.6:
				y += 1
			else:
				x += 1 if r.next() < 0.5 else -1
			step += 1
	return pm.to_texture()


static func cloth() -> ImageTexture:
	var s := 32
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(5)
	var col := PackedFloat64Array()
	for _i in s:
		col.append(0.8 + r.next() * 0.3)
	for y in s:
		for x in s:
			var v := col[x] * (0.88 + r.next() * 0.16)
			v *= 0.8 if (y % 8 == 0 and r.next() < 0.5) else 1.0
			pm.set_px(x, y, 255.0 * v * 0.9, 255.0 * v * 0.86, 255.0 * v * 0.8)
	for _p in 6:
		var px := int(floorf(r.next() * s))
		var py := int(floorf(r.next() * s))
		for i in 3:
			for j in 2:
				pm.mul_px(px + i, py + j, 0.7)
	return pm.to_texture()


static func mist() -> ImageTexture:
	var s := 128
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(33)
	var n1 := TileNoise.new(s, 4, r)
	var n2 := TileNoise.new(s, 8, r)
	var n3 := TileNoise.new(s, 16, r)
	for y in s:
		for x in s:
			var v := n1.sample(x, y) * 0.55 + n2.sample(x, y) * 0.3 + n3.sample(x, y) * 0.15
			var a := clampf((v - 0.32) / 0.45, 0.0, 1.0)
			var c := 255.0 * a * a * (3.0 - 2.0 * a)
			pm.set_px(x, y, c, c, c, 255)
	return pm.to_texture()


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
