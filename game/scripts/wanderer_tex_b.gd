class_name WandererTexB
extends RefCounted
## Wanderer model B's hand-painted pixel textures. Every part gets its own small
## texture, UV-mapped to that part (not tiled), painted in code the way a late-90s
## texture artist would paint it: a few flat shades per material (a ramp), folds and
## creases drawn as a dark line with a lit edge above, seams, stitches, lacing and wrap
## strips drawn pixel by pixel, and ragged hems cut into the alpha. No speckle noise.
## One texel density everywhere (TEXELS_PER_M), so the pixels look the same size all
## over the body. Row 0 of a texture is the top of its part (UV v = 1).

const TEXELS_PER_M := 96.0

# Ramps, darkest to lightest (sRGB). Muted, cool, desaturated.
const HOOD: Array[int] = [0x17171a, 0x262327, 0x333136, 0x443e44, 0x565156, 0x6d6768]
const LEATHER: Array[int] = [0x1e1a1a, 0x282323, 0x362e2a, 0x443b36, 0x554942, 0x695a51]
const BELT: Array[int] = [0x221c18, 0x2e2521, 0x3d312b, 0x4e3f35, 0x5f4e42, 0x735f50]
const IRON: Array[int] = [0x1f1f1f, 0x302f2f, 0x434241, 0x5b5854, 0x73716b, 0x8c8983]
const CORD: Array[int] = [0x140f0c, 0x221a14, 0x33281f, 0x463729, 0x5b4a37, 0x725e48]
const CAPE: Array[int] = [0x242723, 0x343930, 0x464b3e, 0x586050, 0x6d7561, 0x848b77]
const CLOTH: Array[int] = [0x2b2a27, 0x3c3833, 0x4f4944, 0x635b54, 0x796e67, 0x90857a]
const WRAP: Array[int] = [0x282420, 0x352f29, 0x443d36, 0x554c44, 0x665c53, 0x796d62]
const SKIN: Array[int] = [0x392e2b, 0x4f3f38, 0x655148, 0x7b6358, 0x907567, 0xa58678]

const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


static func px(meters: float) -> int:
	return maxi(1, int(roundf(meters * TEXELS_PER_M)))


## A texture being painted: per texel a ramp, a shade level along that ramp (fractional
## levels are resolved with a 4 x 4 ordered dither, like a pixel artist's hand-placed
## checker between two shades) and an alpha (0 = cut away). Columns wrap (u goes around
## the part); rows outside the texture are ignored.
class Canvas:
	var w: int
	var h: int
	var dither := 0.0
	var _ramp := PackedByteArray()
	var _lv := PackedFloat32Array()
	var _alpha := PackedByteArray()
	var _ramps: Array[PackedColorArray] = []

	func _init(width: int, height: int) -> void:
		w = maxi(width, 1)
		h = maxi(height, 1)
		_ramp.resize(w * h)
		_ramp.fill(0)
		_lv.resize(w * h)
		_lv.fill(2.0)
		_alpha.resize(w * h)
		_alpha.fill(255)

	func ramp(hexes: Array[int]) -> int:
		var colors := PackedColorArray()
		for hx in hexes:
			colors.append(Color.hex((hx << 8) | 0xff))
		_ramps.append(colors)
		return _ramps.size() - 1

	func idx(x: int, y: int) -> int:
		if y < 0 or y >= h:
			return -1
		return y * w + posmod(x, w)

	func fill(r: int, lv: float) -> void:
		_ramp.fill(r)
		_lv.fill(lv)

	func put(x: int, y: int, r: int, lv: float) -> void:
		var i := idx(x, y)
		if i >= 0:
			_ramp[i] = r
			_lv[i] = lv

	func set_level(x: int, y: int, lv: float) -> void:
		var i := idx(x, y)
		if i >= 0:
			_lv[i] = lv

	func add(x: int, y: int, d: float) -> void:
		var i := idx(x, y)
		if i >= 0:
			_lv[i] += d

	func level_of(x: int, y: int) -> float:
		var i := idx(x, y)
		return _lv[i] if i >= 0 else 0.0

	func ramp_at(x: int, y: int) -> int:
		var i := idx(x, y)
		return _ramp[i] if i >= 0 else 0

	func cut(x: int, y: int) -> void:
		var i := idx(x, y)
		if i >= 0:
			_alpha[i] = 0

	func solid(x: int, y: int) -> bool:
		var i := idx(x, y)
		return i >= 0 and _alpha[i] > 0

	## Straight pixel line (Bresenham) in one ramp and shade.
	func line(x0: int, y0: int, x1: int, y1: int, r: int, lv: float) -> void:
		for p in line_points(x0, y0, x1, y1):
			put(p.x, p.y, r, lv)

	func add_line(x0: int, y0: int, x1: int, y1: int, d: float) -> void:
		for p in line_points(x0, y0, x1, y1):
			add(p.x, p.y, d)

	static func line_points(x0: int, y0: int, x1: int, y1: int) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		var dx := absi(x1 - x0)
		var dy := -absi(y1 - y0)
		var sx := 1 if x0 < x1 else -1
		var sy := 1 if y0 < y1 else -1
		var err := dx + dy
		var x := x0
		var y := y0
		while true:
			out.append(Vector2i(x, y))
			if x == x1 and y == y1:
				break
			var e2 := 2 * err
			if e2 >= dy:
				err += dy
				x += sx
			if e2 <= dx:
				err += dx
				y += sy
		return out

	## A crease: a dark line with a lit pixel above each of its pixels (light comes from above).
	func crease(x0: int, y0: int, x1: int, y1: int, depth: float) -> void:
		for p in line_points(x0, y0, x1, y1):
			add(p.x, p.y - 1, depth * 0.6)
		for p in line_points(x0, y0, x1, y1):
			add(p.x, p.y, -depth)

	## Lightens every solid texel that touches a cut one inside columns [x0, x0 + ww):
	## the frayed, sun-bleached edge of torn cloth, so the ragged outline reads clearly.
	func rim(x0: int, ww: int, d: float) -> void:
		var edge := PackedByteArray()
		edge.resize(w * h)
		edge.fill(0)
		for y in h:
			for x in range(x0, x0 + ww):
				if not solid(x, y):
					continue
				var open := (y + 1 < h and not solid(x, y + 1)) or (y > 0 and not solid(x, y - 1))
				if x > x0 and not solid(x - 1, y):
					open = true
				if x < x0 + ww - 1 and not solid(x + 1, y):
					open = true
				if open:
					edge[idx(x, y)] = 1
		for i in edge.size():
			if edge[i] == 1:
				_lv[i] += d

	## Resolves the levels to colours: whole levels are the ramp's colours, fractions snap
	## to thirds between two neighbours (soft painted steps); `dither` > 0 breaks those
	## steps up with an ordered 4 x 4 pattern instead.
	func to_texture() -> ImageTexture:
		var bytes := PackedByteArray()
		bytes.resize(w * h * 4)
		for y in h:
			for x in w:
				var i := y * w + x
				var colors := _ramps[_ramp[i]]
				var top := float(colors.size() - 1)
				var lv := clampf(_lv[i], 0.0, top)
				var q: float
				if dither > 0.0:
					var base := floorf(lv)
					var threshold := 0.5 + ((BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0 - 0.5) * dither
					q = base + (1.0 if lv - base > threshold else 0.0)
				else:
					q = roundf(lv * 3.0) / 3.0
				var lo := mini(int(floorf(q)), colors.size() - 1)
				var hi := mini(lo + 1, colors.size() - 1)
				var c := colors[lo].lerp(colors[hi], q - lo)
				bytes[i * 4] = c.r8
				bytes[i * 4 + 1] = c.g8
				bytes[i * 4 + 2] = c.b8
				bytes[i * 4 + 3] = _alpha[i]
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)


# =====================================================================
# Shared pieces
# =====================================================================

## Torn hem: per column, how many rows the cloth reaches past its hem line. Irregular
## pointed tongues (a pixel-stepped triangle each, the point off-centre), now and then
## a long narrow strip, and a few short tears up into the cloth.
static func teeth(cols: int, rng: SeededRng, w_min: int, w_max: int, d_min: float, d_max: float, strips: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(cols)
	var x := 0
	while x < cols:
		var tw := w_min + int(floorf(rng.next() * (w_max - w_min + 1)))
		var depth := lerpf(d_min, d_max, rng.next())
		if rng.next() < strips:
			tw = 2 + int(floorf(rng.next() * 2.0))
			depth = d_max * (1.1 + rng.next() * 0.5)
		var peak := 0.25 + rng.next() * 0.5
		var base := floorf(rng.next() * 2.0)
		for j in tw:
			if x + j >= cols:
				break
			var f := (j + 0.5) / tw
			var k := f / peak if f < peak else (1.0 - f) / (1.0 - peak)
			out[x + j] = base + roundf(depth * k)
		if rng.next() < 0.18 and x + tw < cols:
			out[x + tw - 1] = -2.0 - floorf(rng.next() * 4.0)  # a short tear up into the cloth
		x += tw
	return out


## Cloth that ends in a torn hem inside columns [x0, x0 + ww): cut below hem + teeth,
## a band of grime above the hem, a pale frayed rim along every torn edge.
static func _torn_hem(cv: Canvas, x0: int, ww: int, hem: PackedFloat32Array, tooth: PackedFloat32Array, grime: float) -> void:
	for x in ww:
		var edge := hem[x] + tooth[x]
		for y in cv.h:
			if float(y) >= edge:
				cv.cut(x0 + x, y)
			elif float(y) > hem[x] - 6.0:
				cv.add(x0 + x, y, -grime * clampf((y - (hem[x] - 6.0)) / 6.0, 0.0, 1.0))
	cv.rim(x0, ww, 0.9)


## Hanging folds between crest columns (`ridges`, sorted, in columns of the region
## [x0, x0 + ww)): each crest catches the light, the cloth turning away to its right falls
## into shadow, and the hollow between two crests ends in a crease line that wanders a
## little. A fold starts at its own row (`starts`) and deepens over `grow` rows, so the
## cloth hangs flat at its seam and folds open toward the hem. `around` for parts that go
## all the way around.
static func drape(cv: Canvas, x0: int, ww: int, ridges: PackedFloat32Array, starts: PackedFloat32Array, grow: float, strength: float, around: bool) -> void:
	var n := ridges.size()
	if n == 0:
		return
	var rx := PackedFloat32Array()
	var rs := PackedFloat32Array()
	var gap := ww / float(n)
	rx.append(ridges[n - 1] - ww if around else ridges[0] - gap)
	rs.append(starts[n - 1] if around else starts[0])
	rx.append_array(ridges)
	rs.append_array(starts)
	rx.append(ridges[0] + ww if around else ridges[n - 1] + gap)
	rs.append(starts[0] if around else starts[n - 1])
	for x in ww:
		var xc := x + 0.5
		var ia := 0
		for i in rx.size() - 1:
			if rx[i] <= xc:
				ia = i
		var a := rx[ia]
		var b := rx[ia + 1]
		for y in cv.h:
			var amp := clampf((y - maxf(rs[ia], rs[ia + 1])) / grow, 0.0, 1.0)
			if amp <= 0.0:
				continue
			var tv := 0.5 + 0.12 * sin(y * 0.19 + a * 1.3)
			var t := (xc - a) / (b - a)
			var t2 := 0.5 * t / tv if t < tv else 0.5 + 0.5 * (t - tv) / (1.0 - tv)
			var lv := 0.75 * cos(TAU * t2) - 0.45 * sin(TAU * t2)
			if absf(xc - lerpf(a, b, tv)) < 0.5 and amp > 0.4:
				lv -= 0.8
			cv.add(x0 + x, y, lv * amp * strength)


## Crest columns of a fold function sampled per column (its local maxima).
static func crests(fold: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for x in range(1, fold.size() - 1):
		if fold[x] >= fold[x - 1] and fold[x] > fold[x + 1]:
			out.append(x + 0.5)
	return out


## Wound strips, tight to a limb, over rows [y0, y1): an under layer of three strips wound
## side by side at a slant (each turn advances three strip widths, so the limb is fully
## covered), and now and then a strip crossing back over it at the opposite, steeper
## slant. Each strip: lit top edge, shadowed bottom edge; the three under strips differ a
## little in tone. Everything repeats exactly around the limb (the u seam).
static func wraps(cv: Canvas, r: int, y0: int, y1: int, strip: int, over_period: int, over_strip: int, base: float) -> void:
	var ww := float(cv.w)
	for y in range(y0, y1):
		for x in cv.w:
			var around := float(x) / ww
			var g := y + around * strip * 3.0
			var band := floorf(g / strip)
			var local := g - band * strip
			var tone: Array[float] = [0.0, -0.4, -0.15]
			var lv := base + tone[posmod(int(band), 3)] + 0.25 * sin(around * TAU + 0.7)
			if local < 1.0:
				lv += 0.75
			elif local >= strip - 1.0:
				lv -= 1.0
			if over_period > 0:
				var g2 := y - around * over_period * 2.0
				var band2 := floorf(g2 / over_period)
				var local2 := g2 - band2 * over_period
				var sparse := posmod(int(band2), 3) == 0  # only now and then a strip crosses back
				if sparse and local2 < over_strip:
					lv = base + 0.5 + 0.25 * sin(around * TAU * 2.0)
					if local2 < 1.0:
						lv += 0.9
					elif local2 >= over_strip - 1.0:
						lv -= 0.6
				elif sparse and local2 < over_strip + 1.0:
					lv -= 1.2  # the crossing strip's shadow
			cv.put(x, y, r, lv)


# =====================================================================
# Parts
# =====================================================================

## Hood: plain charcoal cloth, no pattern. Lit toward the peak, a stitched seam down the
## back, and the face opening cut into the alpha as a rounded arch (rows open_top to
## open_bot, open_half texels either side of the front) with a rolled, lit edge around
## it. Two drape folds fall from the chin corners onto the shoulders; the bottom rows,
## where it settles on the shoulder cape, sink into shadow.
static func hood(ww: int, hh: int, open_top: int, open_bot: int, open_half: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var r := cv.ramp(HOOD)
	cv.fill(r, 1.7)
	var c := ww / 2.0
	for y in hh:
		for x in ww:
			var lv := 0.5 * (1.0 - float(y) / hh) - 0.25
			# the sides of the head (away from the face and the back seam) bulge into the light
			lv += 0.2 * absf(sin((x + 0.5) / ww * TAU))
			if y >= hh - 4:
				lv -= 0.12 * (y - hh + 5)
			cv.add(x, y, lv)
	# back seam, stitched
	for y in range(1, hh - 3):
		cv.add(0, y, -0.8)
		cv.add(-1, y, -0.3)
		if y % 3 == 0:
			cv.add(1, y, 0.4)
	# soft creases from the peak down the sides
	for side: float in [-1.0, 1.0]:
		cv.crease(roundi(c + side * ww * 0.36), roundi(hh * 0.1), roundi(c + side * ww * 0.3), open_top + 4, 0.45)
	# the face opening: a rounded arch, pointed a little at the top where the hood peaks
	var span := maxf(1.0, float(open_bot - open_top))
	for y in range(open_top, open_bot + 1):
		var t := (y - open_top) / span
		var half := float(open_half)
		if t < 0.3:
			half *= sqrt(t / 0.3) * 0.85 + 0.15
		elif t > 0.8:
			half *= 1.0 - (t - 0.8) / 0.2 * 0.3
		for x in range(floori(c - half - 1.0), ceili(c + half + 1.0)):
			if absf(x + 0.5 - c) < half:
				cv.cut(x, y)
	# the rolled edge around the opening: lit roll, a shadow line behind it
	var roll: Array[Vector3i] = []
	for y in range(maxi(0, open_top - 3), mini(hh, open_bot + 3)):
		for x in range(roundi(c) - open_half - 4, roundi(c) + open_half + 4):
			if not cv.solid(x, y):
				continue
			var d := 9
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					if cv.idx(x + ox, y + oy) >= 0 and not cv.solid(x + ox, y + oy):
						d = mini(d, maxi(absi(ox), absi(oy)))
			if d <= 2:
				roll.append(Vector3i(x, y, d))
	for e in roll:
		cv.add(e.x, e.y, 0.8 if e.z == 1 else -0.45)
	# drape folds from the chin corners, falling back over the shoulders
	var oc := roundi(c)
	for side: int in [-1, 1]:
		var ex := oc + side * (open_half + 2)
		cv.crease(ex, open_bot - 2, ex + side * 6, hh - 2, 0.7)
		cv.crease(ex + side * 4, open_bot - 7, ex + side * 13, hh - 2, 0.5)
	return cv.to_texture()


## The vest: plain, worn dark-brown leather in four panels (two front, two back),
## pillow-shaded toward their seams, the chest catching light, creases where it bunches
## at the waist, stitched seams, and dark cord laced through punched eyelets up the front.
## Above the neckline and below the belt it shows the dark shirt and the tunic.
static func vest(ww: int, hh: int, neck_row: int, chest_row: int, belt_top: int, belt_bot: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var lea := cv.ramp(LEATHER)
	var cloth := cv.ramp(CLOTH)
	var cord := cv.ramp(CORD)
	var c := ww >> 1
	var seams: Array[int] = [0, roundi(ww * 0.25), c, roundi(ww * 0.75), ww]
	for y in hh:
		for x in ww:
			if y < neck_row:
				cv.put(x, y, cloth, 1.0)
				continue
			if y >= belt_bot - 1:
				cv.put(x, y, cloth, 1.5)
				continue
			var edge := 99.0
			for sx in seams:
				edge = minf(edge, absf(x + 0.5 - sx))
			var lv := 2.35 - 0.9 * maxf(0.0, 1.0 - edge / 6.0)
			var down := clampf(float(y - neck_row) / (belt_top - neck_row), 0.0, 1.0)
			lv += 0.55 * (1.0 - down) - 0.15
			# the chest: a broad lit plane over each breast
			var fy := (y - chest_row) / (0.07 * TEXELS_PER_M)
			var fx := minf(absf(x - (c - 0.1 * TEXELS_PER_M)), absf(x - (c + 0.1 * TEXELS_PER_M))) / (0.1 * TEXELS_PER_M)
			if fy < 1.0 and fy > -1.2 and fx < 1.0:
				lv += 0.35
			# under the arms
			var arm := minf(absf(x - ww * 0.25), absf(x - ww * 0.75)) / 8.0
			if arm < 1.0 and y < chest_row:
				lv -= 0.6 * (1.0 - arm)
			cv.put(x, y, lea, lv)
	# the shadow under the chest, lit edge above it
	for side: int in [-1, 1]:
		cv.crease(c + side * 3, chest_row + 8, c + side * roundi(0.19 * TEXELS_PER_M), chest_row + 5, 0.6)
	# waist creases where the leather bunches over the belt
	var rng := SeededRng.new(31)
	for side: int in [-1, 1]:
		for k in 3:
			var x0 := c + side * (5 + k * 6 + int(floorf(rng.next() * 3.0)))
			var y0 := belt_top - 3 - (k % 2) * 3 - int(floorf(rng.next() * 2.0))
			cv.crease(x0, y0, x0 + side * (3 + int(floorf(rng.next() * 3.0))), y0 - 1, 0.7)
	for x in ww:
		cv.add(x, belt_top - 1, -0.5)
	# stitched side seams
	for sx: int in [seams[1], seams[3]]:
		for y in range(neck_row, belt_top):
			cv.add(sx, y, -0.8)
			if y % 3 == 1:
				cv.add(sx + 1, y, 0.7)
	# the turned neckline edge
	for x in ww:
		cv.add(x, neck_row, 0.9)
		cv.add(x, neck_row + 1, -0.3)
	# the front opening: a narrow dark gap with worn, lit leather edges; dark cord laced
	# through punched eyelets in clear crosses, each crossing catching a little light
	for y in range(neck_row + 1, belt_top):
		cv.put(c, y, cloth, 0.3)
		cv.add(c - 1, y, 0.45)
		cv.add(c + 1, y, 0.45)
	var eyelets: Array[int] = []
	var ey := neck_row + 3
	while ey <= belt_top - 5:
		eyelets.append(ey)
		ey += 6
	for i in eyelets.size() - 1:
		var ya := eyelets[i]
		var yb := eyelets[i + 1]
		cv.line(c - 3, ya, c + 3, yb, cord, 1.3)
		cv.line(c + 3, ya, c - 3, yb, cord, 1.3)
		cv.put(c, (ya + yb) >> 1, cord, 3.2)  # where the top strand crosses
	for e in eyelets:
		cv.put(c - 3, e, cord, 0.0)
		cv.put(c + 3, e, cord, 0.0)
		cv.add(c - 3, e - 1, 0.5)
		cv.add(c + 3, e - 1, 0.5)
	# the lace ends hang below the last eyelets
	var last := eyelets[eyelets.size() - 1] if eyelets.size() > 0 else belt_top - 5
	cv.line(c - 3, last + 1, c - 4, last + 4, cord, 1.5)
	cv.line(c + 3, last + 1, c + 3, last + 3, cord, 1.2)
	# a few pale scuffs where the arms rub
	for p: Vector3i in [Vector3i(c - 13, chest_row + 9, 3), Vector3i(c + 12, chest_row + 11, 2), Vector3i(c + 9, chest_row - 6, 2)]:
		for k in p.z:
			cv.add(p.x + k, p.y, 0.7)
	return cv.to_texture()


## The belt: worn brown leather, pale top edge, stitched along both edges, a small plain
## iron buckle at the front with the tongue through it, the strap end with punched holes,
## and a keeper loop.
static func belt(ww: int, hh: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var b := cv.ramp(BELT)
	var iron := cv.ramp(IRON)
	var cord := cv.ramp(CORD)
	cv.fill(b, 2.4)
	for x in ww:
		cv.set_level(x, 0, 3.6)
		cv.set_level(x, hh - 1, 1.1)
		if x % 3 != 2:
			cv.set_level(x, 1, 2.9)
			cv.set_level(x, hh - 2, 2.1)
		else:
			cv.set_level(x, 1, 1.7)
			cv.set_level(x, hh - 2, 1.3)
	# scratches
	for p: Vector3i in [Vector3i((ww >> 1) - 17, 3, 3), Vector3i((ww >> 1) + 19, hh - 3, 2), Vector3i(8, 3, 3), Vector3i(ww - 12, 3, 2)]:
		for k in p.z:
			cv.add(p.x + k, p.y, 0.9)
	var c := ww >> 1
	# strap end past the buckle (his left): holes, a darker worn tip
	for hx: int in [c + 6, c + 9, c + 12]:
		cv.put(hx, (hh >> 1), cord, 0.0)
		cv.add(hx, (hh >> 1) - 1, 0.6)
	# keeper loop
	for y in hh:
		cv.put(c - 11, y, b, 3.3)
		cv.put(c - 10, y, b, 2.8)
		cv.add(c - 9, y, -1.0)
		cv.add(c - 12, y, -0.6)
	# buckle: a square iron frame, lit top-left, the strap shadowed inside it, the prong
	var x0 := c - 3
	var x1 := c + 3
	for y in hh:
		for x in range(x0, x1 + 1):
			if y == 0 or y == hh - 1 or x == x0 or x == x1:
				var lv := 2.6
				if y == 0 or x == x0:
					lv = 3.4
				if y == hh - 1 or x == x1:
					lv = 1.5
				cv.put(x, y, iron, lv)
			else:
				cv.add(x, y, -0.9)
		cv.add(x1 + 1, y, -1.0)
	for x in range(x0 + 1, c + 1):
		cv.put(x, (hh >> 1), iron, 2.9)
	return cv.to_texture()


## The cape and its shoulder cape share one texture (both sway on the cape material):
## muted green-brown burlap with the long cape's folds in columns [0, cape_w) and the
## shoulder cape's in [cape_w, cape_w + mantle_w). `*_hem` gives each column's hem row,
## `*_fold` the column's fold shading (-1 in a fold's hollow .. 1 on its ridge), both
## taken from the same functions the geometry uses, so paint and shape agree.
static func cape_atlas(hh: int, cape_hem: PackedFloat32Array, cape_fold: PackedFloat32Array,
		mantle_hem: PackedFloat32Array, mantle_fold: PackedFloat32Array) -> ImageTexture:
	var cw := cape_hem.size()
	var mw := mantle_hem.size()
	var cv := Canvas.new(cw + mw, hh)
	var r := cv.ramp(CAPE)
	cv.fill(r, 2.3)
	_sheet(cv, 0, cape_hem, cape_fold, 40.0, 1.0)
	_sheet(cv, cw, mantle_hem, mantle_fold, 18.0, 0.8)
	var rng := SeededRng.new(47)
	_torn_hem(cv, 0, cw, cape_hem, teeth(cw, rng, 5, 11, 4.0, 15.0, 0.05), 0.6)
	_torn_hem(cv, cw, mw, mantle_hem, teeth(mw, rng, 5, 10, 3.0, 11.0, 0.03), 0.4)
	return cv.to_texture()


static func _sheet(cv: Canvas, x0: int, hem: PackedFloat32Array, fold: PackedFloat32Array, grow: float, top_shade: float) -> void:
	var ww := hem.size()
	for x in ww:
		for y in cv.h:
			var lv := 2.35 + 0.25 * fold[x] * clampf(y / grow, 0.0, 1.0)
			if y < 5:
				lv -= (5 - y) * 0.2 * top_shade
			cv.set_level(x0 + x, y, lv)
	var ridges := crests(fold)
	var starts := PackedFloat32Array()
	var rng := SeededRng.new(ww)
	for i in ridges.size():
		starts.append(floorf(rng.next() * grow * 0.5))
	drape(cv, x0, ww, ridges, starts, grow, 0.9, false)
	# the side edges are hemmed: a rolled, slightly lighter edge
	for y in cv.h:
		cv.add(x0, y, 0.5)
		cv.add(x0 + ww - 1, y, 0.5)
		cv.add(x0 + 1, y, -0.3)
		cv.add(x0 + ww - 2, y, -0.3)


## The tunic skirt below the belt: separate flaps split by slits (cut into the alpha,
## opening toward the hem), each flap bowed so its middle catches light, a crease or
## two, the belt's shadow along the top, and a torn hem.
static func tunic(ww: int, hh: int, hem_row: float, slits: Array[float], slit_top: float) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var r := cv.ramp(CLOTH)
	cv.fill(r, 2.3)
	var cols: Array[float] = []
	for s in slits:
		cols.append(s * ww)
	for x in ww:
		var near := 1e9
		var left_edge := 0.0
		var right_edge := float(ww)
		for sc in cols:
			for k: float in [sc - ww, sc, sc + ww]:
				near = minf(near, absf(x + 0.5 - k))
				if k <= x + 0.5:
					left_edge = maxf(left_edge, k)
				else:
					right_edge = minf(right_edge, k)
		var t := clampf((x + 0.5 - left_edge) / maxf(1.0, right_edge - left_edge), 0.0, 1.0)
		for y in hh:
			var lv := 2.3 + 0.7 * (sin(t * PI) - 0.55)
			if y < 3:
				lv -= (3 - y) * 0.4
			cv.set_level(x, y, lv)
	# one soft crease per flap, from the hem up
	for i in cols.size():
		var a := cols[i]
		var b := cols[(i + 1) % cols.size()] + (ww if i == cols.size() - 1 else 0)
		var cx := roundi(lerpf(a, b, 0.35 + 0.1 * (i % 2)))
		cv.crease(cx, roundi(hem_row * 0.45), cx + (1 if i % 2 == 0 else -1), roundi(hem_row - 2.0), 0.7)
	# slits: a narrow V cut from slit_top down to the hem; the flap behind is in shadow
	for sc in cols:
		for y in range(roundi(slit_top), hh):
			var f := clampf((y - slit_top) / maxf(1.0, hem_row - slit_top), 0.0, 1.0)
			var half := 0.5 + f * 3.4
			for x in range(floori(sc - 4.0), ceili(sc + 4.0)):
				var dx := x + 0.5 - sc
				if absf(dx) < half:
					cv.cut(x, y)
				elif dx >= half and dx < half + 1.0:
					cv.add(x, y, -0.9)
				elif dx <= -half and dx > -half - 1.0:
					cv.add(x, y, 0.6)  # the overlapping flap's edge catches the light
	var hem := PackedFloat32Array()
	hem.resize(ww)
	hem.fill(hem_row)
	_torn_hem(cv, 0, ww, hem, teeth(ww, SeededRng.new(53), 5, 10, 4.0, 10.0, 0.0), 0.5)
	return cv.to_texture()


## Trouser leg (one of two torn layers): grey-brown cloth, a few long creases down the
## leg, torn hem.
static func trouser(ww: int, hh: int, hem_row: float, seed_value: int, base: float) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var r := cv.ramp(CLOTH)
	cv.fill(r, base)
	for y in hh:
		for x in ww:
			# the front of the leg (u = 0.5) faces the light a little more than the back
			cv.add(x, y, 0.35 * cos((float(x) / ww - 0.5) * TAU) - 0.15)
	var rng := SeededRng.new(seed_value)
	for k in 3:
		var cx := roundi(ww * (0.3 + 0.2 * k) + rng.next() * 3.0)
		cv.crease(cx, roundi(rng.next() * hh * 0.3), cx + (1 if rng.next() < 0.5 else -1), roundi(hem_row - 2.0 - rng.next() * 4.0), 0.7)
	var hem := PackedFloat32Array()
	hem.resize(ww)
	hem.fill(hem_row)
	_torn_hem(cv, 0, ww, hem, teeth(ww, rng, 4, 8, 3.0, 7.0, 0.0), 0.5)
	return cv.to_texture()


## A wrapped limb segment (forearm, upper arm, shin).
static func wrapped(ww: int, hh: int, strip: int, over_period: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var r := cv.ramp(WRAP)
	cv.fill(r, 2.4)
	wraps(cv, r, 0, hh, strip, over_period, strip - 1, 2.4)
	return cv.to_texture()


## The foot: toes bare (one simple shape), wrapped strips across the middle of the foot,
## the heel bare. u = 0 runs along the top of the foot, u = 0.5 along the sole.
static func foot(ww: int, hh: int, toe_row: int, heel_row: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var skin := cv.ramp(SKIN)
	var wr := cv.ramp(WRAP)
	cv.fill(skin, 2.4)
	wraps(cv, wr, toe_row, heel_row, 4, 8, 3, 2.3)
	for y in hh:
		for x in ww:
			var top := cos(float(x) / ww * TAU)  # 1 on top, -1 on the sole
			cv.add(x, y, 0.35 * top - 0.1)
			if top < -0.55:
				cv.put(x, y, wr, 1.0)  # the sole: dirty wrap underfoot
	for x in ww:
		cv.add(x, toe_row, 0.7)   # the wrap's edge over the toes
		cv.add(x, toe_row - 1, -0.9)
		cv.add(x, heel_row - 1, -0.6)
		cv.add(x, heel_row, -0.6)
	# the toe tip: a darker line where the toes curl under
	for x in ww:
		cv.add(x, 1, -0.4)
	return cv.to_texture()


## The open fire hand: bare skin, finger gaps toward the tips on both faces, knuckles lit
## on the back of the hand.
static func open_hand(ww: int, hh: int, finger_row: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var r := cv.ramp(SKIN)
	cv.fill(r, 2.5)
	for y in hh:
		for x in ww:
			cv.add(x, y, -0.25 * absf(sin(float(x) / ww * TAU)))  # the narrow sides of the hand
	for face: float in [0.0, 0.5]:
		for k: float in [-0.1, 0.0, 0.1]:
			var gx := roundi((face + k) * ww)
			for y in range(finger_row, hh):
				cv.add(gx, y, -1.2)
		for x in range(roundi((face - 0.16) * ww), roundi((face + 0.16) * ww) + 1):
			cv.add(x, finger_row - 1, 0.6 if face == 0.0 else -0.6)
	# the wrap ends over the wrist
	for x in ww:
		cv.put(x, 0, cv.ramp_at(x, 0), 1.4)
	return cv.to_texture()


## A small round part (knee, fist, shoulder, elbow) in one ramp, lit on its upper half,
## with an optional feature: 1 = kneecap, 2 = knuckles.
static func ball(ww: int, hh: int, ramp_hex: Array[int], base: float, feature: int) -> ImageTexture:
	var cv := Canvas.new(ww, hh)
	var r := cv.ramp(ramp_hex)
	cv.fill(r, base)
	for y in hh:
		for x in ww:
			cv.add(x, y, 0.5 * (0.5 - float(y) / hh))
	if feature == 1:
		# kneecap: a lit bump on the front (sphere u = 0.25 faces +Z)
		var fx := ww * 0.25
		for y in hh:
			for x in ww:
				var ex := (x + 0.5 - fx) / (ww * 0.1)
				var ey := (y + 0.5 - hh * 0.45) / (hh * 0.22)
				var q := ex * ex + ey * ey
				if q < 1.0:
					cv.add(x, y, 0.4 * (1.0 - q))
	elif feature == 2:
		for k in 4:
			var gx := roundi(ww * (0.13 + 0.06 * k))
			for y in range(roundi(hh * 0.35), roundi(hh * 0.75)):
				cv.add(gx, y, -1.0)
		for x in range(roundi(ww * 0.1), roundi(ww * 0.34)):
			cv.add(x, roundi(hh * 0.35), 0.7)
	elif feature == 3:
		wraps(cv, r, 0, hh, 4, 0, 0, base)
	return cv.to_texture()


## The rough neck cord: a twisted two-ply rope, one texel thick.
static func neck_cord() -> ImageTexture:
	var cv := Canvas.new(4, 8)
	var r := cv.ramp(CORD)
	cv.dither = 0.0
	for y in 8:
		for x in 4:
			cv.put(x, y, r, 3.0 if (x + y) % 4 < 2 else 1.6)
	return cv.to_texture()
