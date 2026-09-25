extends RefCounted
## Wanderer, variant A: hand-painted pixel textures, drawn in code over each part's own
## mesh layout (a Grid). One texel density for the whole body (D texels per meter), a
## small palette per material, and only painted marks: folds, worn and torn edges,
## seams, wrap strips, lacing, stitches. No random speckle.

const D := 80.0  # texels per meter, everywhere on the body

# Palettes, dark to light (sRGB). Tones 0..5 index the part's palette; tones from 100
# index its `extra` palette (a second material painted into the same texture).
const HOOD: Array[int] = [0x141313, 0x1c1b1a, 0x252322, 0x2f2c2a, 0x3a3734, 0x46423e]
const GREEN: Array[int] = [0x23231c, 0x2c2c23, 0x36352b, 0x414034, 0x4c4a3d, 0x585547]
const CLOTH: Array[int] = [0x2a2521, 0x352f29, 0x413a33, 0x4d453c, 0x5a5147, 0x685e52]
const PANTS: Array[int] = [0x24211e, 0x2e2a26, 0x39342f, 0x443e38, 0x504943, 0x5d554d]
const LEATHER: Array[int] = [0x1a1410, 0x231b15, 0x2d231c, 0x372b22, 0x42342a, 0x4f3f33]
const BELT: Array[int] = [0x241a12, 0x2f231a, 0x3b2d22, 0x47372a, 0x534133, 0x604c3c]
const WRAP: Array[int] = [0x2b241e, 0x372f28, 0x433a31, 0x4c4238, 0x564a3f, 0x5f5245]
const SKIN: Array[int] = [0x45342c, 0x543f35, 0x634b3f, 0x725749, 0x806353, 0x8d6f5d]
const CORD: Array[int] = [0x17130f, 0x201b17, 0x2a241f, 0x342d27, 0x3f372f, 0x4a4138]

const STRIP := 5  # wrap strip width in texels (6 cm)
# one thin dark gap under the strip above, a calm face and a slightly shaded lower
# edge; no per-strip shading, so the wraps read as one wound cloth, not stripes
const STRIP_ROWS: Array[int] = [1, 3, 3, 3, 2]
const WRAP_STEP := 3.0  # texels around the limb per texel the strip rises


## A part's mesh grid laid out in texel space: vertex (column c, row r) sits at
## px[r * (cols + 1) + c]. Rows run down the part, columns across (or around) it.
class Grid:
	var cols: int
	var rows: int
	var w: int
	var h: int
	var px := PackedVector2Array()

	func at(c: int, r: int) -> Vector2:
		return px[r * (cols + 1) + c]

	func row_line(r: int, c0: int, c1: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		for c in range(c0, c1 + 1):
			out.append(at(c, r))
		return out

	func col_line(c: int, r0: int, r1: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		for r in range(r0, r1 + 1):
			out.append(at(c, r))
		return out


## Tones per texel over a Grid, plus the grid coordinate (column, row as floats) under
## each texel center, so painting can follow the mesh (-1 where no quad covers it).
class Paint:
	var w: int
	var h: int
	var cols: int
	var rows: int
	var tone := PackedInt32Array()
	var cf := PackedFloat32Array()
	var rf := PackedFloat32Array()
	var mark := PackedByteArray()

	func _init(g: Grid, base: int) -> void:
		w = g.w
		h = g.h
		cols = g.cols
		rows = g.rows
		tone.resize(w * h)
		tone.fill(base)
		cf.resize(w * h)
		cf.fill(-1.0)
		rf.resize(w * h)
		rf.fill(-1.0)
		mark.resize(w * h)
		mark.fill(0)
		for r in g.rows:
			for c in g.cols:
				_tri(g.at(c, r), g.at(c, r + 1), g.at(c + 1, r), Vector2(c, r), Vector2(c, r + 1), Vector2(c + 1, r))
				_tri(g.at(c + 1, r), g.at(c, r + 1), g.at(c + 1, r + 1), Vector2(c + 1, r), Vector2(c, r + 1), Vector2(c + 1, r + 1))

	func _tri(a: Vector2, b: Vector2, c: Vector2, ta: Vector2, tb: Vector2, tc: Vector2) -> void:
		var v0 := b - a
		var v1 := c - a
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-9:
			return
		var x0 := maxi(0, floori(minf(a.x, minf(b.x, c.x))))
		var x1 := mini(w - 1, ceili(maxf(a.x, maxf(b.x, c.x))))
		var y0 := maxi(0, floori(minf(a.y, minf(b.y, c.y))))
		var y1 := mini(h - 1, ceili(maxf(a.y, maxf(b.y, c.y))))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var v2 := Vector2(x + 0.5, y + 0.5) - a
				var l1 := (v2.x * v1.y - v1.x * v2.y) / den
				var l2 := (v0.x * v2.y - v2.x * v0.y) / den
				var l0 := 1.0 - l1 - l2
				if l0 < -0.02 or l1 < -0.02 or l2 < -0.02:
					continue
				var t := ta * l0 + tb * l1 + tc * l2
				var i := y * w + x
				cf[i] = t.x
				rf[i] = t.y

	func covered(i: int) -> bool:
		return cf[i] >= 0.0

	func set_tone(x: int, y: int, t: int) -> void:
		if x >= 0 and y >= 0 and x < w and y < h:
			tone[y * w + x] = t

	func get_tone(x: int, y: int) -> int:
		return tone[clampi(y, 0, h - 1) * w + clampi(x, 0, w - 1)]

	## Marks the covered texels within width / 2 of a polyline (apply the marks with commit).
	func stroke(line: PackedVector2Array, width: float) -> void:
		var half := width * 0.5
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var x0 := maxi(0, floori(minf(a.x, b.x) - half - 1.0))
			var x1 := mini(w - 1, ceili(maxf(a.x, b.x) + half + 1.0))
			var y0 := maxi(0, floori(minf(a.y, b.y) - half - 1.0))
			var y1 := mini(h - 1, ceili(maxf(a.y, b.y) + half + 1.0))
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					var i := y * w + x
					if not covered(i):
						continue
					var p := Vector2(x + 0.5, y + 0.5)
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < half:
						mark[i] = 1

	## Marks a straight pixel line (Bresenham), covered or not.
	func pixel_line(a: Vector2i, b: Vector2i) -> void:
		var dx := absi(b.x - a.x)
		var dy := -absi(b.y - a.y)
		var sx := 1 if a.x < b.x else -1
		var sy := 1 if a.y < b.y else -1
		var err := dx + dy
		var p := a
		while true:
			if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h:
				mark[p.y * w + p.x] = 1
			if p == b:
				break
			var e2 := 2 * err
			if e2 >= dy:
				err += dy
				p.x += sx
			if e2 <= dx:
				err += dx
				p.y += sy

	## Shifts every marked texel's tone by `d` (or sets it to `to` when to >= 0), once, and clears the marks.
	func commit(d: int, to: int = -1) -> void:
		for i in mark.size():
			if mark[i] != 0:
				tone[i] = to if to >= 0 else tone[i] + d
				mark[i] = 0

	func texture(pal: Array[int], extra: Array[int] = []) -> ImageTexture:
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var t := tone[y * w + x]
				var hex: int
				if t >= 100 and not extra.is_empty():
					hex = extra[clampi(t - 100, 0, extra.size() - 1)]
				else:
					hex = pal[clampi(t, 0, pal.size() - 1)]
				img.set_pixel(x, y, Color.hex((hex << 8) | 0xff))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)


static func _lerp_at(values: PackedFloat32Array, f: float) -> float:
	var i := clampi(floori(f), 0, values.size() - 1)
	var j := mini(i + 1, values.size() - 1)
	return lerpf(values[i], values[j], clampf(f - i, 0.0, 1.0))


## Hanging cloth (mantle, cape, tunic flaps, trousers, hood cowl). `folds` (per column,
## -1 valley .. 1 ridge) matches the folds modeled into the mesh. Each deep valley gets
## one straight painted crease, from row `fold_from` (staggered a little per crease) down
## to the hem; with `crease` > 1.2 the lower half of it doubles to 2 texels. `edges` are
## the torn and cut edges, darkened by a thin line; rows above `top_shade` sit in the
## shadow of the layer over them.
static func cloth(g: Grid, pal: Array[int], folds: PackedFloat32Array, fold_from: float,
		edges: Array[PackedVector2Array], top_shade: float, crease: float = 1.0) -> ImageTexture:
	var p := Paint.new(g, 3)
	for i in p.tone.size():
		if p.covered(i) and p.rf[i] < top_shade:
			p.tone[i] = 2
	if crease > 0.0:
		var n := 0
		for c in range(1, g.cols):
			if not (folds[c] < -0.5 and folds[c] <= folds[c - 1] and folds[c] <= folds[c + 1]):
				continue
			var r0 := clampf(fold_from + 0.6 * (n % 3), 0.0, g.rows - 1.0)
			n += 1
			var top := g.at(c, floori(r0)).lerp(g.at(c, mini(floori(r0) + 1, g.rows)), r0 - floorf(r0))
			var bot := g.at(c, g.rows - 1)
			var a := Vector2i(roundi(top.x - 0.5), roundi(top.y))
			var b := Vector2i(roundi(bot.x - 0.5), roundi(bot.y) - 1)
			p.pixel_line(a, b)
			if crease > 1.2:
				var m := Vector2i((a.x + b.x) >> 1, (a.y + b.y) >> 1)
				p.pixel_line(m + Vector2i(1, 0), b + Vector2i(1, 0))
		for i in p.mark.size():
			if not p.covered(i):
				p.mark[i] = 0
		p.commit(-1)
	for e in edges:
		p.stroke(e, 1.6)
	p.commit(-1)
	return p.texture(pal)


## The pointed hood: plain charcoal cloth, a lighter rolled rim around the face, and
## soft folds where the cowl settles on the shoulders.
static func hood(g: Grid, folds: PackedFloat32Array, cowl_row: int, rim: Array[PackedVector2Array]) -> ImageTexture:
	var p := Paint.new(g, 3)
	for i in p.tone.size():
		if p.covered(i) and p.rf[i] > cowl_row and _lerp_at(folds, p.cf[i]) < -0.75:
			p.tone[i] = 2
	for e in rim:
		p.stroke(e, 2.2)
	p.commit(1)
	p.stroke(g.row_line(g.rows, 0, g.cols), 1.4)
	p.commit(-1)
	return p.texture(HOOD)


## The laced leather vest. `front_x` is the texel column of the front center; `y_at`
## maps a height (m) to its texel row down the front. Detail sits at the lacing; the
## panels stay calm: side seams, worn lighter edges at the opening, and a few creases
## at the waist where the leather bends.
static func vest(g: Grid, front_x: int, y_at: Callable) -> ImageTexture:
	var p := Paint.new(g, 3)
	var neck_y: int = y_at.call(1.53)
	var lace_top: int = y_at.call(1.485)
	var lace_bot: int = y_at.call(1.08)
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			if y < neck_y:
				p.tone[i] = 1  # the neck, in the shade of the hood
			elif absi(x - front_x) > 22 and p.covered(i):
				p.tone[i] = 2  # the flanks turn away and pick up grime
	# side seams
	var q := g.cols >> 2
	p.stroke(g.col_line(q, 1, g.rows - 1), 1.0)
	p.stroke(g.col_line(g.cols - q, 1, g.rows - 1), 1.0)
	p.commit(-1)
	# waist creases where the leather bends, both flanks
	for side: int in [-1, 1]:
		for k in 3:
			var cx := front_x + side * (11 + k * 3)
			var cy: int = y_at.call(1.17 - k * 0.025)
			p.pixel_line(Vector2i(cx, cy), Vector2i(cx + side * 2, cy + 1))
	p.commit(-1)
	# the lacing: the two front edges meet in a thin dark seam, and the cord crosses
	# over it in a chain of X's (a crossing every 4 texels)
	for y in range(lace_top - 2, lace_bot + 1):
		p.set_tone(front_x, y, 1)
	var y0 := lace_top
	while y0 + 4 <= lace_bot:
		p.pixel_line(Vector2i(front_x - 2, y0), Vector2i(front_x + 2, y0 + 4))
		p.pixel_line(Vector2i(front_x + 2, y0), Vector2i(front_x - 2, y0 + 4))
		y0 += 4
	p.commit(0, 105)
	return p.texture(LEATHER, CORD)


## Worn belt: dark rolled edges, one line of stitching (dark dashes) under the top
## edge, and the used holes on his left of the buckle, stretched from wear.
static func belt(g: Grid, front_x: int) -> ImageTexture:
	var p := Paint.new(g, 3)
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			var r := p.rf[i]
			if not p.covered(i):
				continue
			if r < 1.0 or r > g.rows - 1:
				p.tone[i] = 1  # the rolled edges
			elif y == ceili(g.at(0, 1).y) and x % 3 != 0:
				p.tone[i] = 2
	var mid_y := int((g.at(0, 1).y + g.at(0, g.rows - 1).y) * 0.5)
	for k in 4:
		var hx := front_x + 6 + k * 3
		p.set_tone(hx, mid_y, 0)
		p.set_tone(hx + 1, mid_y, 1 if k < 2 else 2)  # the used holes are stretched
	return p.texture(BELT)


## The strip under texel (x, y): strips rise one texel every WRAP_STEP texels around
## the limb, a clean regular stair (pixel-art diagonal); where the turn comes back round
## (the back of the limb, column 0) the strips meet unevenly, like a real wrap's overlap.
static func _wrap_tone(x_around: float, y: float) -> int:
	var s := (y + floorf(x_around / WRAP_STEP)) / STRIP
	var k := floori(s)
	var sub := clampi(int((s - k) * STRIP), 0, STRIP - 1)
	return STRIP_ROWS[sub]


## Cloth strips wound at an angle around a limb: each strip has a thin dark gap above
## it, a calm face and a shaded lower edge. `x0` is the texel column where the strips
## start (the limb's back seam). With `crossing`, a strip wound the other way lies over
## the front (figure-eight wraps, as on the shins).
static func wraps(g: Grid, crossing: bool) -> ImageTexture:
	var p := Paint.new(g, 3)
	var x0 := g.at(0, 0).x
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			if not p.covered(i):
				continue
			var around := p.cf[i] / g.cols
			var t := _wrap_tone(x + 0.5 - x0, y + 0.5)
			if crossing and absf(around - 0.5) < 0.24:
				var s2 := (y + 0.5 - floorf((x + 0.5 - x0) / 2.0)) / STRIP
				var k2 := floori(s2)
				if k2 == -1 or k2 == 4:
					var sub := clampi(int((s2 - k2) * STRIP), 0, STRIP - 1)
					t = STRIP_ROWS[sub]
			p.tone[i] = t
	return p.texture(WRAP)


## Bare skin (knees, hands): flat, with a few dark lines (`lines`) where parts fold.
static func skin(g: Grid, lines: Array[PackedVector2Array]) -> ImageTexture:
	var p := Paint.new(g, 3)
	for i in p.tone.size():
		if p.covered(i) and p.rf[i] > g.rows - 1.2:
			p.tone[i] = 2
	for l in lines:
		p.stroke(l, 1.0)
	p.commit(-1)
	return p.texture(SKIN)


## Wrapped foot: rows run from the toe tip (0) to the heel (rows). Bare toes as one
## simple shape, the wraps around the arch and ankle (edge slanted the way the strip
## winds), and the heel bare.
static func foot(g: Grid, toe_row: float, heel_row: float) -> ImageTexture:
	var p := Paint.new(g, 3)
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			if not p.covered(i):
				continue
			var around := p.cf[i] / g.cols
			var r := p.rf[i]
			var slant := 0.2 * sin(around * TAU)
			if r < toe_row + slant:
				p.tone[i] = 103
			elif r > heel_row - 0.4 * cos(around * TAU):
				p.tone[i] = 102
			else:
				p.tone[i] = _wrap_tone(x + 0.5 - g.at(0, 0).x, y + 0.5)
	return p.texture(WRAP, SKIN)


## A rough twisted cord: two plies seen as slanted bands.
static func cord(g: Grid) -> ImageTexture:
	var p := Paint.new(g, 3)
	for y in p.h:
		for x in p.w:
			p.tone[y * p.w + x] = 2 if posmod(x + y, 3) == 0 else 3
	return p.texture(CORD)
