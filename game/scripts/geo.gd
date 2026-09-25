class_name Geo
extends RefCounted
## Ports of the Three.js primitive geometries the sketch uses, vertex-for-vertex, so the
## low-poly silhouettes match. UVs are kept in Three's convention (v up); shaders flip v
## when sampling. Three winds front faces counter-clockwise, Godot clockwise, so every
## triangle is reversed when the mesh is built.


class Data:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()  # optional; used by the swaying cloth (hang weight in x)
	var idx := PackedInt32Array()

	func add(p: Vector3, n: Vector3, t: Vector2) -> void:
		pos.append(p)
		nrm.append(n)
		uv.append(t)

	func tri(a: int, b: int, c: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(c)

	func transformed(xf: Transform3D) -> Data:
		var out := Data.new()
		var nb := xf.basis.inverse().transposed()
		for i in pos.size():
			out.add(xf * pos[i], (nb * nrm[i]).normalized(), uv[i])
		out.uv2 = uv2.duplicate()
		out.idx = idx.duplicate()
		return out

	## Appends another part (same attributes) into this one.
	func merge(other: Data) -> Data:
		var base := pos.size()
		pos.append_array(other.pos)
		nrm.append_array(other.nrm)
		uv.append_array(other.uv)
		uv2.append_array(other.uv2)
		for i in other.idx:
			idx.append(base + i)
		return self

	## Area-weighted smooth normals over the indexed triangles, like BufferGeometry.computeVertexNormals.
	func compute_normals() -> void:
		var acc := PackedVector3Array()
		acc.resize(pos.size())
		acc.fill(Vector3.ZERO)
		for t in range(0, idx.size(), 3):
			var a := idx[t]
			var b := idx[t + 1]
			var c := idx[t + 2]
			var n := (pos[c] - pos[b]).cross(pos[a] - pos[b])
			acc[a] += n
			acc[b] += n
			acc[c] += n
		for i in pos.size():
			nrm[i] = acc[i].normalized()

	## Loft-style grids repeat their first column at the end (u = 0 and u = 1); share
	## the normals there so the seam shows no crease.
	func weld_seam(rows: int, seg: int) -> void:
		for r in rows:
			var a := r * (seg + 1)
			var n := (nrm[a] + nrm[a + seg]).normalized()
			nrm[a] = n
			nrm[a + seg] = n

	func to_mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_TEX_UV] = uv
		if uv2.size() == pos.size():
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var rev := PackedInt32Array()
		rev.resize(idx.size())
		for t in range(0, idx.size(), 3):
			rev[t] = idx[t]
			rev[t + 1] = idx[t + 2]
			rev[t + 2] = idx[t + 1]
		arrays[Mesh.ARRAY_INDEX] = rev
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


static func box(w: float, h: float, d: float) -> Data:
	var g := Data.new()
	# (u axis, v axis, w axis, udir, vdir, width, height, depth) per face: px, nx, py, ny, pz, nz
	_box_plane(g, 2, 1, 0, -1, -1, d, h, w)
	_box_plane(g, 2, 1, 0, 1, -1, d, h, -w)
	_box_plane(g, 0, 2, 1, 1, 1, w, d, h)
	_box_plane(g, 0, 2, 1, 1, -1, w, d, -h)
	_box_plane(g, 0, 1, 2, 1, -1, w, h, d)
	_box_plane(g, 0, 1, 2, -1, -1, w, h, -d)
	return g


static func _box_plane(g: Data, u: int, v: int, w: int, udir: float, vdir: float, width: float, height: float, depth: float) -> void:
	var start := g.pos.size()
	for iy in 2:
		var y := iy * height - height / 2.0
		for ix in 2:
			var x := ix * width - width / 2.0
			var p := Vector3.ZERO
			p[u] = x * udir
			p[v] = y * vdir
			p[w] = depth / 2.0
			var n := Vector3.ZERO
			n[w] = 1.0 if depth > 0.0 else -1.0
			g.add(p, n, Vector2(ix, 1 - iy))
	var a := start
	var b := start + 2
	var c := start + 3
	var dd := start + 1
	g.tri(a, b, dd)
	g.tri(b, c, dd)


static func cylinder(r_top: float, r_bot: float, h: float, radial: int, height_segs: int = 1, open_ended: bool = false) -> Data:
	var g := Data.new()
	var half := h / 2.0
	var slope := (r_bot - r_top) / h
	var rows: Array[PackedInt32Array] = []
	var index := 0
	for y in height_segs + 1:
		var row := PackedInt32Array()
		var v := float(y) / height_segs
		var radius := v * (r_bot - r_top) + r_top
		for x in radial + 1:
			var u := float(x) / radial
			var theta := u * TAU
			var st := sin(theta)
			var ct := cos(theta)
			g.add(Vector3(radius * st, -v * h + half, radius * ct), Vector3(st, slope, ct).normalized(), Vector2(u, 1.0 - v))
			row.append(index)
			index += 1
		rows.append(row)
	for x in radial:
		for y in height_segs:
			var a := rows[y][x]
			var b := rows[y + 1][x]
			var c := rows[y + 1][x + 1]
			var d := rows[y][x + 1]
			if r_top > 0.0 or y != 0:
				g.tri(a, b, d)
			if r_bot > 0.0 or y != height_segs - 1:
				g.tri(b, c, d)
	if not open_ended:
		if r_top > 0.0:
			_cylinder_cap(g, true, r_top, half, radial)
		if r_bot > 0.0:
			_cylinder_cap(g, false, r_bot, half, radial)
	return g


static func _cylinder_cap(g: Data, top: bool, radius: float, half: float, radial: int) -> void:
	var sgn := 1.0 if top else -1.0
	var center_start := g.pos.size()
	for _x in radial:
		g.add(Vector3(0.0, half * sgn, 0.0), Vector3(0.0, sgn, 0.0), Vector2(0.5, 0.5))
	var center_end := g.pos.size()
	for x in radial + 1:
		var theta := float(x) / radial * TAU
		var ct := cos(theta)
		var st := sin(theta)
		g.add(Vector3(radius * st, half * sgn, radius * ct), Vector3(0.0, sgn, 0.0), Vector2(ct * 0.5 + 0.5, st * 0.5 * sgn + 0.5))
	for x in radial:
		var c := center_start + x
		var i := center_end + x
		if top:
			g.tri(i, i + 1, c)
		else:
			g.tri(i + 1, i, c)


static func sphere(radius: float, width_segs: int, height_segs: int) -> Data:
	var g := Data.new()
	var grid: Array[PackedInt32Array] = []
	var index := 0
	for iy in height_segs + 1:
		var row := PackedInt32Array()
		var v := float(iy) / height_segs
		var u_off := 0.0
		if iy == 0:
			u_off = 0.5 / width_segs
		elif iy == height_segs:
			u_off = -0.5 / width_segs
		for ix in width_segs + 1:
			var u := float(ix) / width_segs
			var p := Vector3(-radius * cos(u * TAU) * sin(v * PI), radius * cos(v * PI), radius * sin(u * TAU) * sin(v * PI))
			g.add(p, p.normalized(), Vector2(u + u_off, 1.0 - v))
			row.append(index)
			index += 1
		grid.append(row)
	for iy in height_segs:
		for ix in width_segs:
			var a := grid[iy][ix + 1]
			var b := grid[iy][ix]
			var c := grid[iy + 1][ix]
			var d := grid[iy + 1][ix + 1]
			if iy != 0:
				g.tri(a, b, d)
			if iy != height_segs - 1:
				g.tri(b, c, d)
	return g


## Smooth tube through a stack of elliptical rings, top ring first. Each ring is
## Vector4(y, radius_x, radius_z, z_offset). u runs around starting at the back, so the
## front (+Z) sits at u = 0.5; v runs with height (1 at the top ring, 0 at the bottom)
## like Three's cylinder. A ring with a near-zero radius closes the tube into a tip.
## `skip` optionally marks quads to leave out: skip.call(ring_index, segment_index) -> bool.
static func loft(rings: Array[Vector4], seg: int, skip: Callable = Callable()) -> Data:
	var g := Data.new()
	var y_top := rings[0].x
	var y_bot := rings[rings.size() - 1].x
	var span := y_top - y_bot if absf(y_top - y_bot) > 1e-6 else 1.0
	for rg in rings:
		for x in seg + 1:
			var u := float(x) / seg
			var theta := u * TAU + PI
			g.add(Vector3(rg.y * sin(theta), rg.x, rg.w + rg.z * cos(theta)), Vector3.UP, Vector2(u, (rg.x - y_bot) / span))
	for r in rings.size() - 1:
		for x in seg:
			if skip.is_valid():
				var skipped: bool = skip.call(r, x)
				if skipped:
					continue
			var a := r * (seg + 1) + x
			var b := a + seg + 1
			g.tri(a, b, a + 1)
			g.tri(b, b + 1, a + 1)
	g.compute_normals()
	g.weld_seam(rings.size(), seg)
	return g


static func plane(w: float, h: float) -> Data:
	var g := Data.new()
	for iy in 2:
		for ix in 2:
			g.add(Vector3(ix * w - w / 2.0, -(iy * h - h / 2.0), 0.0), Vector3(0, 0, 1), Vector2(ix, 1 - iy))
	g.tri(0, 2, 1)
	g.tri(2, 3, 1)
	return g


## PlaneGeometry rotated -90 degrees about X, lying on the floor facing up.
static func floor_plane(w: float, h: float) -> Data:
	return plane(w, h).transformed(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO))


static func ring(inner: float, outer: float, theta_segs: int) -> Data:
	var g := Data.new()
	var radius := inner
	for _j in 2:
		for i in theta_segs + 1:
			var seg := float(i) / theta_segs * TAU
			var p := Vector3(radius * cos(seg), radius * sin(seg), 0.0)
			g.add(p, Vector3(0, 0, 1), Vector2((p.x / outer + 1.0) / 2.0, (p.y / outer + 1.0) / 2.0))
		radius += outer - inner
	for i in theta_segs:
		g.tri(i, i + theta_segs + 1, i + 1)
		g.tri(i + theta_segs + 1, i + theta_segs + 2, i + 1)
	return g


## IcosahedronGeometry(1, 1): 80 flat triangles, not indexed.
static func icosahedron() -> Data:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vs: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var faces: Array[int] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var g := Data.new()
	for f in range(0, faces.size(), 3):
		var a := vs[faces[f]]
		var b := vs[faces[f + 1]]
		var c := vs[faces[f + 2]]
		# subdivision with detail 1, laid out like Three's v[i][j] grid
		var v00 := a
		var v01 := a.lerp(b, 0.5)
		var v02 := b
		var v10 := a.lerp(c, 0.5)
		var v11 := b.lerp(c, 0.5)
		var v20 := c
		var tris: Array[Vector3] = [v01, v10, v00, v01, v11, v10, v02, v11, v01, v11, v20, v10]
		for k in range(0, tris.size(), 3):
			var base := g.pos.size()
			for q in 3:
				var p := tris[k + q].normalized()
				g.add(p, p, Vector2.ZERO)
			g.tri(base, base + 1, base + 2)
	return g
