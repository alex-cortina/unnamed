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


# ----- the wanderer's outfit (muted base tones; the materials tint them) -----

## Coarse burlap weave, 64 x 64: 2 x 2 over-under threads, loose and missing threads,
## dirt and a drifting green / ochre stain. `holes` punches torn holes (alpha 0) and
## `fringe` (0..1 of the height) tears the bottom rows into uneven strips for a hem.
static func burlap(seed_value: int, holes: int, fringe: float) -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(seed_value)
	var dirt := TileNoise.new(s, 4, r)
	var stain := TileNoise.new(s, 8, r)
	var col := PackedFloat64Array()
	var row := PackedFloat64Array()
	for _i in s:
		col.append(0.8 + r.next() * 0.3)
		row.append(0.8 + r.next() * 0.3)
	for y in s:
		for x in s:
			var warp := ((x >> 1) + (y >> 1)) % 2 == 0
			var v := (col[x] if warp else row[y] * 0.86) * (0.88 + r.next() * 0.16)
			if (x % 2 == 1 and warp) or (y % 2 == 1 and not warp):
				v *= 0.9  # thread edge
			var d := clampf((dirt.sample(x, y) - 0.42) * 2.2, 0.0, 1.0)
			var h := stain.sample(x, y) - 0.5
			pm.set_px(x, y,
				215.0 * v * (1.0 - d * 0.35) * (1.0 - h * 0.3),
				205.0 * v * (1.0 - d * 0.42) * (1.0 + h * 0.06),
				180.0 * v * (1.0 - d * 0.55) * (1.0 - absf(h) * 0.25))
	# missing and loose threads
	for _t in 14:
		var x := int(floorf(r.next() * s))
		var y := int(floorf(r.next() * s))
		var along_x := r.next() < 0.5
		var length := 3 + int(floorf(r.next() * 7))
		var k := 0.5 if r.next() < 0.7 else 1.3
		for i in length:
			if along_x:
				pm.mul_px(x + i, y, k)
			else:
				pm.mul_px(x, y + i, k)
	# torn holes with frayed, darkened rims (kept clear of the hem)
	for _h in holes:
		var cx := r.next() * s
		var cy := 6.0 + r.next() * s * 0.55
		var rx := 1.5 + r.next() * 2.5
		var ry := 1.2 + r.next() * 2.0
		for yy in range(int(cy - ry * 1.6) - 1, int(cy + ry * 1.6) + 2):
			for xx in range(int(cx - rx * 1.6) - 1, int(cx + rx * 1.6) + 2):
				var dx := (xx + 0.5 - cx) / rx
				var dy := (yy + 0.5 - cy) / ry
				var dd := dx * dx + dy * dy
				if dd < 0.75 + r.next() * 0.4:
					pm.set_alpha(xx, yy, 0.0)
				elif dd < 2.2:
					pm.mul_px(xx, yy, 0.62 + r.next() * 0.2)
	# ragged hem: strips of uneven length, the torn ends darker
	if fringe > 0.0:
		var x := 0
		while x < s:
			var w := 1 + int(floorf(r.next() * 3.0))
			var depth := int(floorf(fringe * s * (0.15 + 0.85 * r.next())))
			for i in w:
				for j in depth:
					pm.set_alpha(x + i, s - 1 - j, 0.0)
				for j in 3:
					pm.mul_px(x + i, s - 1 - depth - j, 0.6 + 0.13 * j)
			x += w
	return pm.to_texture()


## Worn leather, 32 x 32: mottled tone, dark creases, pale scuffs.
static func leather(seed_value: int) -> ImageTexture:
	var s := 32
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(seed_value)
	_leather_fill(pm, r)
	return pm.to_texture()


static func _leather_fill(pm: Pixmap, r: SeededRng) -> void:
	var n1 := TileNoise.new(pm.w, 4, r)
	var n2 := TileNoise.new(pm.w, 8, r)
	for y in pm.h:
		for x in pm.w:
			var v := 0.62 + 0.4 * n1.sample(x, y) + 0.16 * n2.sample(x, y) + r.next() * 0.08
			pm.set_px(x, y, 220.0 * v, 200.0 * v, 185.0 * v)
	for _c in 8:
		var x := int(floorf(r.next() * pm.w))
		var y := int(floorf(r.next() * pm.h))
		var k := 0.6 if r.next() < 0.65 else 1.25
		for _i in 3 + int(floorf(r.next() * 6.0)):
			pm.mul_px(x, y, k)
			x += 1 if r.next() < 0.7 else 0
			y += 1 if r.next() < 0.5 else -1


## The laced leather vest, 64 x 32, wrapped once around the torso (front at u = 0.5):
## a dark lacing gap down the front crossed by pale laces, and stitched side seams.
static func vest() -> ImageTexture:
	var pm := Pixmap.new(64, 32)
	var r := SeededRng.new(17)
	_leather_fill(pm, r)
	for y in 32:
		for x: int in [15, 16, 47, 48]:
			pm.mul_px(x, y, 0.62)  # side seams
		pm.mul_px(27, y, 0.7)  # worn edges along the opening
		pm.mul_px(36, y, 0.7)
	# the dark lacing gap with eyelets, and pale laces crossing it
	var lace: Array[int] = [0, 1, 2, 1]
	for y in range(7, 26):
		for x in range(29, 35):
			pm.mul_px(x, y, 0.22 if x == 29 or x == 34 else 0.3)
		var k := lace[y % 4]
		pm.set_px(30 + k, y, 228, 208, 160)
		pm.set_px(33 - k, y, 210, 188, 140)
	# the shirt shows above the vest, at the neck and over the shoulders
	for y in 7:
		for x in 64:
			var v := 0.85 + r.next() * 0.2
			pm.set_px(x, y, 105.0 * v, 98.0 * v, 84.0 * v)
	return pm.to_texture()


## Plain, tightly woven dark cloth (hood, sleeves, trousers), 32 x 32.
static func plain_cloth(seed_value: int) -> ImageTexture:
	var s := 32
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(seed_value)
	var n := TileNoise.new(s, 4, r)
	for y in s:
		for x in s:
			var v := 0.78 + 0.22 * n.sample(x, y) + r.next() * 0.08
			if (x + y) % 2 == 0:
				v *= 0.95
			pm.set_px(x, y, 215.0 * v, 205.0 * v, 195.0 * v)
	return pm.to_texture()


## Pale felt for the folded boot cuffs, 16 x 16: soft blotches.
static func felt() -> ImageTexture:
	var s := 16
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(29)
	var n := TileNoise.new(s, 4, r)
	for y in s:
		for x in s:
			var v := 0.78 + 0.25 * n.sample(x, y) + r.next() * 0.06
			pm.set_px(x, y, 230.0 * v, 220.0 * v, 185.0 * v)
	return pm.to_texture()


## Linen strips wound around the forearms, 32 x 32: slanted bands with dark gaps.
static func wraps() -> ImageTexture:
	var s := 32
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(37)
	var band := PackedFloat64Array()
	for _i in 8:
		band.append(0.78 + r.next() * 0.3)
	for y in s:
		for x in s:
			var k := (x + y) % 32
			var v := band[k >> 2] * (0.9 + r.next() * 0.12)
			if k % 4 == 0:
				v *= 0.55
			pm.set_px(x, y, 225.0 * v, 212.0 * v, 185.0 * v)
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



# ----- the overgrown prison yard (room.gd): placeholders until the art pipeline's textures -----

## Pale sandstone blocks (the prison's walls): warm beige courses with softer, lighter mortar
## than the dungeon's, weathered by a faint grime. Tiles.
static func prison_wall() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(61)
	var grime := TileNoise.new(s, 4, r)
	var row_h := 16
	for row in 4:
		var y0 := row * row_h
		var x := (row % 2) * 13 + int(floorf(r.next() * 8.0))
		var x_end := x + s
		while x < x_end:
			var w := 14 + int(floorf(r.next() * 14.0))
			if x_end - (x + w) < 10:
				w = x_end - x
			var tone := 0.86 + r.next() * 0.22
			var warm := r.next() * 0.08
			var base := Vector3(182.0 * tone, 172.0 * tone * (1.0 - warm * 0.3), 148.0 * tone * (1.0 - warm))
			for j in row_h:
				for i in w:
					var px := x + i
					var py := y0 + j
					if i == 0 or j == 0:
						pm.set_px(px, py, 122, 110, 90)
						continue
					var k := 0.9 + r.next() * 0.14
					if j == 1 or i == 1:
						k *= 1.06
					if j == row_h - 1 or i == w - 1:
						k *= 0.84
					var gr := grime.sample(px, py)
					k *= 0.86 + gr * 0.16
					var moss := clampf((gr - 0.55) * 3.0, 0.0, 0.6)  # green moss in the damp patches
					pm.set_px(px, py, base.x * k * (1.0 - moss * 0.4), base.y * k * (1.0 - moss * 0.12), base.z * k * (1.0 - moss * 0.55))
			x += w
	for _c in 5:
		var x := int(floorf(r.next() * s))
		var y := int(floorf(r.next() * s))
		for _step in 5 + int(floorf(r.next() * 6.0)):
			pm.mul_px(x, y, 0.7)
			if r.next() < 0.6:
				y += 1
			else:
				x += 1 if r.next() < 0.5 else -1
	return pm.to_texture()


## The yard's ground: dirt and short grass in a few flat, chunky tones, with bright blades and dark specks.
static func overgrown_ground() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(62)
	var patch := TileNoise.new(s, 4, r)
	var fine := TileNoise.new(s, 12, r)
	var dirt := Vector3(104, 86, 60)
	var grass := Vector3(82, 100, 48)
	for y in s:
		for x in s:
			var g := clampf(patch.sample(x, y) * 1.5 - 0.25 + (fine.sample(x, y) - 0.5) * 0.6, 0.0, 1.0)
			g = roundf(g * 3.0) / 3.0
			var c := dirt.lerp(grass, g)
			var k := 0.88 + r.next() * 0.2
			pm.set_px(x, y, c.x * k, c.y * k, c.z * k)
	for _i in 90:
		var x := int(floorf(r.next() * s))
		var y := int(floorf(r.next() * s))
		if r.next() < 0.6:
			pm.set_px(x, y, 124, 136, 64)  # a bright blade
			pm.set_px(x, y - 1, 110, 124, 58)
		else:
			pm.mul_px(x, y, 0.62)
	return pm.to_texture()


## Old flagstones for the yard's paths: cool grey slabs, dark mossy gaps, and holes (alpha 0) where
## the ground has swallowed them. Tiles.
static func flagstones() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(63)
	var buried := TileNoise.new(s, 3, r)
	var rows: Array[int] = [15, 17, 16, 16]
	var y0 := 0
	for rh in rows:
		var x := int(floorf(r.next() * s))
		var x_end := x + s
		while x < x_end:
			var w := 12 + int(floorf(r.next() * 12.0))
			if x_end - (x + w) < 10:
				w = x_end - x
			var tone := 0.82 + r.next() * 0.3
			var base := Vector3(150.0 * tone, 144.0 * tone, 128.0 * tone)
			for j in rh:
				for i in w:
					var px := x + i
					var py := y0 + j
					if i == 0 or j == 0:
						pm.set_px(px, py, 56, 70, 40)
						continue
					var k := 0.88 + r.next() * 0.2
					if i == w - 1 or j == rh - 1:
						k *= 0.8
					pm.set_px(px, py, base.x * k, base.y * k, base.z * k)
			x += w
		y0 += rh
	for y in s:
		for x in s:
			var b := buried.sample(x, y) + r.next() * 0.12
			if b > 0.74:
				pm.set_alpha(x, y, 0.0)
			elif b > 0.62:
				pm.mul_px(x, y, 0.8, 0.92, 0.66)  # moss creeping over the edge
	return pm.to_texture()


## A clump of grass blades on a clear card (alpha 0 around them), 32 x 48: dark olive at the root,
## lighter at the tip, some yellower; `flower_hex` (0: none) adds a few small flowers of that color.
## The root is the bottom row.
static func grass_blades(seed_value: int, flower_hex: int) -> ImageTexture:
	var w := 32
	var h := 48
	var pm := Pixmap.new(w, h)
	for y in h:
		for x in w:
			pm.set_px(x, y, 64, 96, 36, 0)
	var r := SeededRng.new(seed_value)
	var tips: Array[Vector2i] = []
	for _b in 18:
		var x := 2.0 + r.next() * (w - 5)
		var top := int(floorf(h * (0.06 + r.next() * 0.42)))
		var lean := (r.next() - 0.5) * 0.45
		var curve := (r.next() - 0.5) * 0.02
		var bright := 0.8 + r.next() * 0.4
		var yellow := r.next() * r.next()
		var y := h - 1
		while y >= top:
			var t := float(h - 1 - y) / float(maxi(h - 1 - top, 1))
			var c := Vector3(38, 54, 24).lerp(Vector3(100.0 + 50.0 * yellow, 134.0, 56.0 - 14.0 * yellow), t) * bright
			pm.set_px(int(floorf(x)), y, c.x, c.y, c.z, 255)
			if t < 0.5:
				pm.set_px(int(floorf(x)) + 1, y, c.x * 0.85, c.y * 0.85, c.z * 0.85, 255)
			x += lean + curve * (h - y)
			y -= 1
		tips.append(Vector2i(int(floorf(x)), top))
	if flower_hex != 0:
		var fc := Mats.srgb(flower_hex)
		for i in 5:
			var tip := tips[i * 3 + 1]
			# a small flower: a lit center and four petals
			var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
			for c in cells:
				var k := 1.0 if c == Vector2i.ZERO else 0.82
				pm.set_px(tip.x + c.x, tip.y + c.y, fc.r * 255.0 * k, fc.g * 255.0 * k, fc.b * 255.0 * k, 255)
			pm.set_px(tip.x, tip.y, 236, 206, 96, 255)
	return pm.to_texture()


## Ivy hanging from the top edge on a clear card: vines wandering down with leaves along them, a thick
## band of leaves along the top. Tiles side to side.
static func ivy() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	for y in s:
		for x in s:
			pm.set_px(x, y, 46, 74, 30, 0)
	var r := SeededRng.new(64)
	for _v in 14:
		var x := r.next() * s
		var length := int(floorf(s * (0.35 + r.next() * 0.63)))
		for y in length:
			x += (r.next() - 0.5) * 1.3
			pm.set_px(int(floorf(x)), y, 62, 56, 36)
			for _k in 2:
				if r.next() < 0.75 * (1.0 - float(y) / s) + 0.2:
					_leaf(pm, r, x + (r.next() - 0.5) * 8.0, y + (r.next() - 0.5) * 3.0)
	for _l in 170:
		_leaf(pm, r, r.next() * s, r.next() * r.next() * 26.0)
	return pm.to_texture()


## Tree crowns: leafy greens in stepped tones, covered in small leaves. Tiles.
static func foliage() -> ImageTexture:
	var s := 64
	var pm := Pixmap.new(s, s)
	var r := SeededRng.new(65)
	var n := TileNoise.new(s, 6, r)
	for y in s:
		for x in s:
			var k := 0.62 + roundf(n.sample(x, y) * 3.0) / 3.0 * 0.4 + r.next() * 0.08
			pm.set_px(x, y, 56.0 * k, 72.0 * k, 34.0 * k)
	for _l in 160:
		_leaf(pm, r, r.next() * s, r.next() * s)
	return pm.to_texture()


## Tree bark: brown vertical ridges with dark furrows. Tiles.
static func bark() -> ImageTexture:
	var w := 32
	var h := 64
	var pm := Pixmap.new(w, h)
	var r := SeededRng.new(66)
	var cols := PackedFloat32Array()
	for x in w:
		cols.append(0.7 + r.next() * 0.4)
	for y in h:
		for x in w:
			var k := cols[x] * (0.9 + r.next() * 0.14)
			pm.set_px(x, y, 92.0 * k, 72.0 * k, 52.0 * k)
	for _f in 9:
		var x := int(floorf(r.next() * w))
		var y := int(floorf(r.next() * h))
		for _s in 10 + int(floorf(r.next() * 20.0)):
			pm.mul_px(x, y, 0.5)
			y += 1
			if r.next() < 0.2:
				x += 1 if r.next() < 0.5 else -1
	return pm.to_texture()


## Damp moss creeping up the foot of a wall on a clear card: solid dark green at the bottom row,
## ragged and thinning upward. Tiles side to side.
static func moss_skirt() -> ImageTexture:
	var w := 64
	var h := 32
	var pm := Pixmap.new(w, h)
	var r := SeededRng.new(67)
	var n := TileNoise.new(w, 8, r)
	for y in h:
		var t := float(y) / (h - 1)  # 0 at the top, 1 at the ground
		for x in w:
			var k := 0.75 + r.next() * 0.3
			var a := 255.0 if n.sample(x, y * 2.0) * 0.8 + r.next() * 0.2 < t * 1.1 - 0.05 else 0.0
			pm.set_px(x, y, 58.0 * k, 74.0 * k * (1.1 - t * 0.2), 34.0 * k, a)
	return pm.to_texture()


## A small leaf (a few pixels, a lit top edge) at (cx, cy).
static func _leaf(pm: Pixmap, r: SeededRng, cx: float, cy: float) -> void:
	var tone := 0.72 + r.next() * 0.48
	var x := int(floorf(cx))
	var y := maxi(int(floorf(cy)), 1)
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, -1), Vector2i(0, -1)]
	for c in cells:
		pm.set_px(x + c.x, y + c.y, 64.0 * tone, 86.0 * tone, 40.0 * tone)
	pm.set_px(x, y - 1, 116.0 * tone, 138.0 * tone, 68.0 * tone)
