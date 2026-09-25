extends RefCounted
## Hand-painted pixel textures for wanderer model C ("readability first").
##
## Every part gets its own small texture, drawn in code at one texel density (D texels
## per meter), so a pixel is the same size everywhere on the body. Colors are sRGB and
## final: the materials use a white albedo. Big, calm value shapes come first (they
## survive the far game camera); the little detail there is has a reason: seams,
## lacing, belt holes, worn and dirty hems, wrap strips.

const D := 96.0  # texels per meter

# ----- palette (muted, cool, desaturated) -----
const HOOD := Color(0.135, 0.132, 0.142)       # charcoal, the darkest mass
const MANTLE := Color(0.33, 0.33, 0.25)         # muted green-brown, the lightest big mass
const CAPE := Color(0.215, 0.22, 0.165)          # same cloth, a step darker
const VEST := Color(0.19, 0.135, 0.1)           # dark-brown leather
const VEST_GAP := Color(0.085, 0.066, 0.052)
const LACE := Color(0.125, 0.1, 0.08)           # dark cord
const BELT := Color(0.24, 0.17, 0.12)
const TUNIC := Color(0.205, 0.19, 0.17)         # grey-brown cloth, the long layer
const TUNIC_TOP := Color(0.25, 0.232, 0.205)    # the short top layer, a step lighter
const TROUSER_OUT := Color(0.225, 0.205, 0.18)
const TROUSER_IN := Color(0.18, 0.165, 0.148)
const WRAP := Color(0.33, 0.28, 0.225)          # muted brown strips
const SKIN := Color(0.46, 0.355, 0.295)
const CORD := Color(0.3, 0.265, 0.205)


class Canvas:
	var w: int
	var h: int
	var img: Image

	func _init(width: int, height: int, base: Color) -> void:
		w = maxi(width, 2)
		h = maxi(height, 2)
		img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		img.fill(base)

	func put(x: int, y: int, c: Color) -> void:
		if y >= 0 and y < h:
			img.set_pixel(posmod(x, w), y, c)

	func at(x: int, y: int) -> Color:
		return img.get_pixel(posmod(x, w), clampi(y, 0, h - 1))

	## Multiplies the color (keeps alpha): k < 1 darker, k > 1 lighter.
	func shade(x: int, y: int, k: float) -> void:
		if y >= 0 and y < h:
			var px := posmod(x, w)
			var c := img.get_pixel(px, y)
			img.set_pixel(px, y, Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), c.a))

	func cut(x: int, y: int) -> void:
		if y >= 0 and y < h:
			var px := posmod(x, w)
			var c := img.get_pixel(px, y)
			c.a = 0.0
			img.set_pixel(px, y, c)

	func rect(x0: int, y0: int, rw: int, rh: int, c: Color) -> void:
		for y in range(y0, y0 + rh):
			for x in range(x0, x0 + rw):
				put(x, y, c)

	## Bresenham line, either painting `c` or (when k > 0) shading by k.
	func line(x0: int, y0: int, x1: int, y1: int, c: Color, k: float = 0.0) -> void:
		var dx := absi(x1 - x0)
		var dy := -absi(y1 - y0)
		var sx := 1 if x0 < x1 else -1
		var sy := 1 if y0 < y1 else -1
		var err := dx + dy
		var x := x0
		var y := y0
		while true:
			if k > 0.0:
				shade(x, y, k)
			else:
				put(x, y, c)
			if x == x1 and y == y1:
				break
			var e2 := 2 * err
			if e2 >= dy:
				err += dy
				x += sx
			if e2 <= dx:
				err += dx
				y += sy

	func to_texture() -> ImageTexture:
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)


static func tone(c: Color, k: float) -> Color:
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), 1.0)


## Row (texel) at height y, from (y, row) pairs sorted top to bottom.
static func row_at(rows: PackedVector2Array, y: float) -> int:
	for i in rows.size() - 1:
		var a := rows[i]
		var b := rows[i + 1]
		if y <= a.x and y >= b.x:
			return int(roundf(lerpf(a.y, b.y, (a.x - y) / maxf(a.x - b.x, 1e-6))))
	return int(rows[0].y) if y > rows[0].x else int(rows[rows.size() - 1].y)


## A soft fold: a dark crease with a light ridge beside it, drifting sideways as it
## falls. Strongest in the middle, fading out at both ends.
static func fold(cv: Canvas, x0: int, y0: int, y1: int, drift: int, depth: float = 0.8) -> void:
	fold_along(cv, func(_u: float, _y: float) -> int: return x0, 0.0, y0, y1, drift, depth)


## A fold that follows cloth column `u` of a drape as it falls (x_at maps (u, row) to
## the texel column, see Part.x_at in wanderer_model_c.gd).
static func fold_along(cv: Canvas, x_at: Callable, u: float, y0: int, y1: int, drift: int, depth: float = 0.8) -> void:
	for y in range(y0, y1 + 1):
		var t := float(y - y0) / maxf(y1 - y0, 1)
		var cx: int = x_at.call(u, float(y))
		var x := cx + int(roundf(drift * t))
		var s := sin(t * PI)
		cv.shade(x, y, lerpf(1.0, depth, s))
		cv.shade(x + 1, y, lerpf(1.0, (1.0 + depth) * 0.5, s))  # the crease turns away softly
		cv.shade(x - 1, y, lerpf(1.0, 1.0 + (1.0 - depth) * 0.5, s))


## Ragged hem: `edge[x]` is where the cloth ends in texel column x (from the geometry).
## Small torn teeth are notched up into it (runs of 1-3 texels, 0..`tooth` deep) and the
## last rows above the tear are darker, worn and dirty.
static func hem(cv: Canvas, edge: PackedFloat32Array, seed_value: int, tooth: int) -> void:
	var r := SeededRng.new(seed_value)
	var x := 0
	var last := -1
	while x < cv.w:
		var run := 2 + int(r.next() * 3.0)
		var depth := int(r.next() * (tooth + 1))
		if depth == last:
			depth = (depth + 1) % (tooth + 1)  # neighbours differ, so the edge reads torn
		last = depth
		for i in run:
			var px := x + i
			if px >= cv.w:
				break
			var e := int(floorf(edge[px])) - depth
			for y in range(maxi(e, 0), cv.h):
				cv.cut(px, y)
			cv.shade(px, e - 1, 0.72)
			cv.shade(px, e - 2, 0.84)
			cv.shade(px, e - 3, 0.93)
		x += run


## Cloth strips wound around a limb at an angle. `per_turn` strips per turn around, so
## the spiral closes seamlessly at the texture's wrap. Across one strip, top to bottom:
## the dark gap where it tucks under the turn above, its lit top edge, the face, and
## its lower edge rolling away. Neighbouring strips differ a little in tone (hand-set
## order, not noise), so the winding reads.
const BAND: Array[float] = [0.6, 1.14, 1.02, 0.9]
const STRIP_TONES: Array[float] = [1.0, 0.93, 1.05, 0.97, 1.02, 0.95, 1.04]


static func wind(cv: Canvas, y0: int, y1: int, per_turn: int = 3) -> void:
	var strip := BAND.size()
	var drop := float(strip * per_turn) / cv.w
	for y in range(y0, y1):
		for x in cv.w:
			var s := float(y) + x * drop
			var k := posmod(floori(s), strip)
			var idx := floori(s / strip)
			cv.put(x, y, tone(WRAP, STRIP_TONES[posmod(idx, STRIP_TONES.size())] * BAND[k]))


## A neat finishing turn: one strip wound flat (not at an angle) from row y down,
## with the dark gap under it where the angled strips start.
static func finish_turn(cv: Canvas, y: int) -> void:
	for x in cv.w:
		for i in BAND.size():
			cv.put(x, y + i, tone(WRAP, 0.98 * BAND[(i + 1) % BAND.size()]))
		cv.put(x, y + BAND.size(), tone(WRAP, 0.6))


# =====================================================================
# Parts
# =====================================================================

## Hood (loft, u = 0 at the back, front at u = 0.5). `rows`: (y, row) per ring.
## `open_rows` = rows of the face opening's top and bottom; `open_u` its half width in u.
static func hood(w: int, h: int, rows: PackedVector2Array, open_rows: Vector2i, open_u: float) -> ImageTexture:
	var cv := Canvas.new(w, h, HOOD)
	var cx := w >> 1
	var ow := int(ceilf(open_u * w))
	# center back seam, from the tip down to the cowl
	var seam_end := row_at(rows, 1.59)
	for y in range(0, seam_end):
		cv.shade(0, y, 0.78)
		cv.shade(1, y, 1.12)
	# two soft folds falling from the crown down each side toward the back
	fold(cv, int(w * 0.33), row_at(rows, 1.9), row_at(rows, 1.62), -4, 0.8)
	fold(cv, int(w * 0.69), row_at(rows, 1.9), row_at(rows, 1.62), 4, 0.8)
	# the brim's worn edge over the face catches a little light
	for x in range(cx - ow, cx + ow):
		cv.shade(x, open_rows.x - 1, 1.2)
	# the cowl bunches on the shoulders: a fold across the back
	var y := row_at(rows, 1.55)
	for x in w:
		var back := absf(float(x) / w - 0.5) * 2.0  # 1 at the back, 0 at the front
		if back > 0.4:
			cv.shade(x, y, 0.72)
			cv.shade(x, y - 1, 1.12)
	return cv.to_texture()


## The shoulder mantle (drape, u from the left front edge around the back to the right
## one). A rolled collar with the drawstring cord in it, rolled front edges, a few long
## folds from the shoulders, and a torn, dirty hem.
static func mantle(w: int, h: int, edge: PackedFloat32Array, x_at: Callable) -> ImageTexture:
	var cv := Canvas.new(w, h, MANTLE)
	# rolled collar and the cord running through it
	for x in w:
		cv.shade(x, 0, 0.78)
		cv.put(x, 1, CORD)
		cv.put(x, 2, tone(CORD, 0.8))
		cv.shade(x, 3, 0.78)
		cv.shade(x, 4, 1.08)
	# rolled front edges
	for y in h:
		var l: int = x_at.call(0.0, float(y))
		var r: int = x_at.call(1.0, float(y))
		cv.shade(l, y, 0.7)
		cv.shade(l + 1, y, 1.1)
		cv.shade(r - 1, y, 0.7)
		cv.shade(r - 2, y, 1.1)
	# long folds from the shoulders, spreading with the cloth (placed by hand, few)
	for f: Vector4 in [Vector4(0.12, 1, 0.8, 14), Vector4(0.25, -1, 0.76, 10), Vector4(0.4, 2, 0.78, 12),
			Vector4(0.5, 0, 0.74, 16), Vector4(0.6, -2, 0.78, 12), Vector4(0.75, 1, 0.76, 10), Vector4(0.88, -1, 0.8, 14)]:
		var x: int = x_at.call(f.x, float(h))
		fold_along(cv, x_at, f.x, int(f.w), int(edge[clampi(x, 0, w - 1)]) - 3, int(f.y) * 2, f.z)
	hem(cv, edge, 51, 4)
	return cv.to_texture()


## The long cape (drape, u from his left edge around the back to the right edge).
static func cape(w: int, h: int, edge: PackedFloat32Array, x_at: Callable) -> ImageTexture:
	var cv := Canvas.new(w, h, CAPE)
	# rolled side edges
	for y in h:
		var l: int = x_at.call(0.0, float(y))
		var r: int = x_at.call(1.0, float(y))
		cv.shade(l, y, 0.7)
		cv.shade(l + 1, y, 1.1)
		cv.shade(r - 1, y, 0.7)
		cv.shade(r - 2, y, 1.1)
	# a few long folds from the shoulder blades, spreading toward the hem
	for f: Vector3 in [Vector3(0.14, 2, 0.78), Vector3(0.33, -2, 0.75), Vector3(0.5, 3, 0.78), Vector3(0.68, -1, 0.76), Vector3(0.85, 2, 0.8)]:
		var x: int = x_at.call(f.x, float(h))
		fold_along(cv, x_at, f.x, 14, int(edge[clampi(x, 0, w - 1)]) - 4, int(f.y), f.z)
	# the lowest stretch drags and gets dirty: a darker band above the hem
	for x in w:
		var e := int(edge[x])
		for y in range(e - 12, e - 4):
			cv.shade(x, y, 0.93)
	hem(cv, edge, 53, 4)
	return cv.to_texture()


## Vest (loft over the torso, front at u = 0.5): plain dark leather. Two front panels
## meet down the middle; from the neck to mid-chest they part in a narrow V, laced
## across with dark cord. Stitched side seams, creases where it bends.
static func vest(w: int, h: int, rows: PackedVector2Array) -> ImageTexture:
	var cv := Canvas.new(w, h, VEST)
	var cx := w >> 1
	var neck := row_at(rows, 1.53)
	var lace_end := row_at(rows, 1.3)
	var waist := row_at(rows, 1.02)
	# the neck line shows as a darker collar under the hood
	for x in w:
		for y in range(0, neck):
			cv.shade(x, y, 0.72)
	# front panels' seams, from the shoulders down to the waist
	for y in range(neck, waist):
		var t := float(y - neck) / maxf(waist - neck, 1)
		var off := int(roundf(lerpf(0.16, 0.11, t) * w))
		cv.shade(cx - off, y, 0.78)
		cv.shade(cx - off - 1, y, 1.08)
		cv.shade(cx + off, y, 0.78)
		cv.shade(cx + off + 1, y, 1.08)
	# side seams with stitches
	for y in range(neck, waist):
		for sx: int in [w >> 2, (w * 3) >> 2]:
			cv.shade(sx, y, 0.72)
			if y % 3 == 0:
				cv.shade(sx + 1, y, 1.15)
	# the laced V: a dark opening narrowing down to a closed seam
	for y in range(neck, waist):
		var t := clampf(float(y - neck) / maxf(lace_end - neck, 1), 0.0, 1.0)
		if y >= lace_end:
			cv.shade(cx, y, 0.72)  # below the lacing the panels meet in a plain seam
			continue
		var half := int(roundf(lerpf(1.0, 0.0, t)))
		for x in range(cx - half, cx + half + 1):
			cv.put(x, y, VEST_GAP)
		cv.shade(cx - half - 1, y, 1.14)  # the panels' worn, rolled edges
		cv.shade(cx + half + 1, y, 1.14)
	var y0 := neck + 2
	while y0 + 3 < lace_end:
		var t := float(y0 - neck) / maxf(lace_end - neck, 1)
		var half := int(roundf(lerpf(1.0, 0.0, t))) + 1
		cv.line(cx - half, y0, cx + half, y0 + 4, LACE)
		cv.line(cx + half, y0, cx - half, y0 + 4, LACE)
		y0 += 6
	# where the leather bends: short creases at the waist sides and under the arms
	for c: Vector3i in [Vector3i(int(w * 0.31), waist - 8, 4), Vector3i(int(w * 0.66), waist - 7, 4),
			Vector3i(int(w * 0.29), neck + 12, 3), Vector3i(int(w * 0.7), neck + 13, 3)]:
		for i in c.z:
			cv.shade(c.x + i, c.y + (i >> 1), 0.74)
			cv.shade(c.x + i, c.y + (i >> 1) - 1, 1.1)
	return cv.to_texture()


## Belt (loft ring, front at u = 0.5): dark edges, the strap's end with its holes
## running on past the buckle toward his left, worn light where the buckle rubs.
static func belt(w: int, h: int) -> ImageTexture:
	var cv := Canvas.new(w, h, BELT)
	var cx := w >> 1
	for x in w:
		cv.shade(x, 0, 0.7)
		cv.shade(x, h - 1, 0.7)
	var end_x := cx + 12
	for y in h:
		cv.shade(end_x, y, 0.6)
	for hx: int in [cx + 5, cx + 8, cx + 11]:
		cv.put(hx, h >> 1, VEST_GAP)
	for x in range(cx - 7, cx + 4):
		cv.shade(x, 1, 1.12)
	return cv.to_texture()


## Skirt layer (drape all the way around, u = 0 at the back). Gathered under the belt,
## cut into flaps by slits (at `slits`, u) that widen toward the torn, dirty hem.
static func tunic(w: int, h: int, edge: PackedFloat32Array, x_at: Callable, slits: PackedFloat32Array, slit_top: int,
		base: Color, seed_value: int) -> ImageTexture:
	var cv := Canvas.new(w, h, base)
	# gathered under the belt: short pleats
	for i in 14:
		var u := (i + 0.5) / 14.0
		fold_along(cv, x_at, u, 1, 5 + (i * 5) % 3, 0, 0.84)
	for x in w:
		cv.shade(x, 0, 0.7)
	# back seam
	for y in h:
		var l: int = x_at.call(0.0, float(y))
		var r: int = x_at.call(1.0, float(y))
		cv.shade(l, y, 0.8)
		cv.shade(r - 1, y, 0.8)
	# one long fold down the middle of each flap
	var bounds := PackedFloat32Array([0.0])
	bounds.append_array(slits)
	bounds.append(1.0)
	for i in bounds.size() - 1:
		var u := (bounds[i] + bounds[i + 1]) * 0.5
		fold_along(cv, x_at, u, 8, h - 6, 1 - 2 * (i % 2), 0.82)
	# slits: cut up from the hem, a V that widens downward; the flap edges roll darker
	for su in slits:
		for y in range(slit_top, h):
			var t := float(y - slit_top) / maxf(h - slit_top, 1)
			var sx: int = x_at.call(su, float(y))
			var half := int(t * 2.5)
			for x in range(sx - half, sx + half + 1):
				cv.cut(x, y)
			cv.shade(sx - half - 1, y, 0.76)
			cv.shade(sx + half + 1, y, 0.76)
		var top_x: int = x_at.call(su, float(slit_top - 1))
		cv.shade(top_x, slit_top - 1, 0.7)
	hem(cv, edge, seed_value, 3)
	return cv.to_texture()


## One torn trouser layer around the thigh (drape all the way around, u = 0 at the back).
static func trousers(w: int, h: int, edge: PackedFloat32Array, x_at: Callable, base: Color, seed_value: int) -> ImageTexture:
	var cv := Canvas.new(w, h, base)
	for y in h:
		var sx: int = x_at.call(0.0, float(y))
		cv.shade(sx, y, 0.8)  # inner seam at the back
	fold_along(cv, x_at, 0.44, 3, h - 4, 1, 0.8)
	fold_along(cv, x_at, 0.62, 5, h - 4, -1, 0.82)
	hem(cv, edge, seed_value, 3)
	return cv.to_texture()


## Wrapped arm (loft, row 0 at the top): strips all the way down, a neat finishing
## turn at the top, and the strip's tucked end.
static func wraps(w: int, h: int, seed_value: int, per_turn: int = 3) -> ImageTexture:
	var cv := Canvas.new(w, h, WRAP)
	wind(cv, 0, h, per_turn)
	finish_turn(cv, 1)
	var ex := int(w * (0.55 + 0.1 * (seed_value % 3)))
	cv.line(ex, h >> 1, ex + 3, (h >> 1) + 1, tone(WRAP, 0.55))
	return cv.to_texture()


## Shin (loft in the knee's space, row 0 at the top): the bare knee above `skin_row`,
## a neat finishing turn, then strips wound down to the ankle.
static func shin(w: int, h: int, skin_row: int) -> ImageTexture:
	var cv := Canvas.new(w, h, SKIN)
	wind(cv, skin_row, h, 3)
	finish_turn(cv, skin_row)
	for x in w:
		cv.shade(x, skin_row - 1, 0.82)  # the strips' top edge shades the skin
	# the kneecap catches a little light at the front
	var cx := w >> 1
	for y in range(maxi(skin_row - 5, 0), skin_row - 2):
		for x in range(cx - 2, cx + 3):
			cv.shade(x, y, 1.08)
	return cv.to_texture()


## Foot (loft along the foot: row 0 at the toe tip, u = 0 on top, 0.5 under the sole).
## Bare toes as one shape, a bare heel, strips around the arch and instep.
static func foot(w: int, h: int, toe_row: int, heel_row: int) -> ImageTexture:
	var cv := Canvas.new(w, h, SKIN)
	wind(cv, toe_row, h, 2)
	finish_turn(cv, toe_row)
	# the heel shows bare below and behind; the strips pass over its top
	for y in range(heel_row, h):
		for x in w:
			var u := float(x) / w
			if absf(u - 0.5) < 0.3:
				cv.put(x, y, SKIN)
	for x in w:
		cv.shade(x, toe_row - 1, 0.8)
		if absf(float(x) / w - 0.5) < 0.3:
			cv.shade(x, heel_row, 0.8)
	return cv.to_texture()


## Hand (loft down the hand: row 0 at the wrist): plain skin, the fingers' edges
## drawn on the last rows, both faces, and a knuckle line.
static func hand(w: int, h: int) -> ImageTexture:
	var cv := Canvas.new(w, h, SKIN)
	for y in range(h - 5, h):
		for fx: float in [0.43, 0.5, 0.57, 0.93, 0.0, 0.07]:
			cv.shade(int(fx * w), y, 0.8)
	for x in w:
		cv.shade(x, h - 6, 0.88)
		cv.shade(x, 0, 0.85)
	return cv.to_texture()
