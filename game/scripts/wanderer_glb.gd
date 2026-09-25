class_name WandererGlb
extends RefCounted
## Model E as a glb file, for editing its shapes by hand in Blender, and back into the
## game as model F (wanderer_model_f.gd). See art/models/wanderer/README.md.
##
## Export: `godot --path game -- --export-model --variant=e` builds model E in its rest
## pose, names every part and joint (PARTS, JOINTS) and writes FILE. Each part keeps
## what the game's shaders need: UV (flipped to glTF's v-down on the way out and back
## on the way in; the game keeps Three's v-up), UV2 (cloth hang weight, TEXCOORD_1) and
## the vertex colors (cloth bone weights and leg push, COLOR_0). Materials in the file
## are only a preview for Blender (the textures, crisp); the game uses model E's own.
##
## Import (model F): model E is built as usual, then each part's shape (and where it
## sits on its joint) is taken from the glb part of the same name. New parts are added
## (with a warning), missing ones left out (with a warning).

const E := preload("res://scripts/wanderer_model_e.gd")

## The glb, from the folder that holds the Godot project (the repository root).
const FILE := "art/models/wanderer/wanderer.glb"
const ROOT := "wanderer"
const JOINT_PREFIX := "joint_"
const WAIST := "waist"  # new parts with no better home hang here (the upper body)

## Each joint's parts (meshes), in the order model E builds them.
const PARTS: Dictionary[String, Array] = {
	"wanderer": [],
	"pelvis": ["tunic"],
	"hip_left": ["trousers_left", "trousers_under_left"],
	"knee_left": ["kneecap_left", "shin_left"],
	"ankle_left": ["ankle_wrap_left", "foot_left"],
	"hip_right": ["trousers_right", "trousers_under_right"],
	"knee_right": ["kneecap_right", "shin_right"],
	"ankle_right": ["ankle_wrap_right", "foot_right"],
	"waist": ["vest", "belt", "buckle", "belt_strap_tip", "hood", "hood_face", "cord_left", "cord_end_left",
		"cord_right", "cord_end_right", "cord_knot", "cape", "shoulder_cape"],
	"shoulder_left": ["shoulder_ball_left", "upper_arm_left"],
	"elbow_left": ["elbow_ball_left", "forearm_left"],
	"hand_left": ["hand_left", "thumb_left"],
	"shoulder_right": ["shoulder_ball_right", "upper_arm_right"],
	"elbow_right": ["elbow_ball_right", "forearm_right"],
	"hand_right": ["fist_right"],
	"sword": ["sword_grip", "sword_pommel", "sword_guard", "sword_blade"],
}

## Each joint's child joints, in the order model E builds them.
const JOINTS: Dictionary[String, Array] = {
	"wanderer": ["pelvis", "waist"],
	"pelvis": ["hip_left", "hip_right"],
	"hip_left": ["knee_left"],
	"knee_left": ["ankle_left"],
	"ankle_left": [],
	"hip_right": ["knee_right"],
	"knee_right": ["ankle_right"],
	"ankle_right": [],
	"waist": ["shoulder_left", "shoulder_right"],
	"shoulder_left": ["elbow_left"],
	"elbow_left": ["hand_left"],
	"hand_left": [],
	"shoulder_right": ["elbow_right", "hand_right"],
	"elbow_right": [],
	"hand_right": ["sword"],
	"sword": [],
}


## Model E's parts and joints by name (joint names without JOINT_PREFIX; the root is ROOT).
class Layout:
	var parts: Dictionary[String, MeshInstance3D] = {}
	var joint_of: Dictionary[String, String] = {}  # part -> its joint
	var joints: Dictionary[String, Node3D] = {}


## The glb's full path.
static func path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(FILE).simplify_path()


## Names model E's joints (JOINT_PREFIX + name) and parts (their meshes: + "_mesh") under
## `root`, the node model E was built under. Null, with an error, if E no longer
## matches PARTS and JOINTS.
static func name_parts(root: Node3D) -> Layout:
	var layout := Layout.new()
	return layout if _name_joint(root, ROOT, layout) else null


static func _name_joint(node: Node3D, joint: String, layout: Layout) -> bool:
	var parts: Array = PARTS[joint]
	var joints: Array = JOINTS[joint]
	var meshes: Array[MeshInstance3D] = []
	var kids: Array[Node3D] = []
	for c in node.get_children():
		if c is MeshInstance3D:
			meshes.append(c as MeshInstance3D)
		elif c is Node3D:
			kids.append(c as Node3D)
	if meshes.size() != parts.size() or kids.size() != joints.size():
		push_error("wanderer_glb.gd: joint '%s' has %d parts and %d joints in model E, the names list %d and %d; update PARTS and JOINTS"
			% [joint, meshes.size(), kids.size(), parts.size(), joints.size()])
		return false
	layout.joints[joint] = node
	for i in meshes.size():
		var part: String = parts[i]
		meshes[i].name = part
		meshes[i].mesh.resource_name = part + "_mesh"  # Blender names need to differ from the part's
		layout.parts[part] = meshes[i]
		layout.joint_of[part] = joint
	for i in kids.size():
		var child: String = joints[i]
		kids[i].name = JOINT_PREFIX + child
		if not _name_joint(kids[i], child, layout):
			return false
	return true


# =====================================================================
# Export
# =====================================================================

## Writes model E, in its rest pose, to FILE. Returns OK or the error.
static func export_model() -> Error:
	var root := Node3D.new()
	root.name = ROOT
	E.build(root)
	for c in root.get_children():
		if not c is Node3D:
			root.remove_child(c)  # the cloth driver
			c.free()
	var layout := name_parts(root)
	if layout == null:
		root.free()
		return FAILED
	var previews: Dictionary[Material, StandardMaterial3D] = {}
	for part in layout.parts:
		var mi := layout.parts[part]
		if not previews.has(mi.material_override):
			previews[mi.material_override] = _preview_mat(mi.material_override, part)
		mi.mesh = _flip_uv(mi.mesh as ArrayMesh, previews[mi.material_override])
		mi.material_override = null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK:
		err = DirAccess.make_dir_recursive_absolute(path().get_base_dir())
	if err == OK:
		err = doc.write_to_filesystem(state, path())
	root.free()
	return err


## A plain material for looking at a part in Blender: its texture (nearest filtering, so
## the pixels stay crisp) or its color, double-sided where the game draws both sides.
static func _preview_mat(src: Material, part: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = ("cord" if part.begins_with("cord") else part) + "_material"  # named after its first part
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var sm := src as ShaderMaterial
	if sm == null:
		return m
	if sm.shader == Mats.VOID:
		m.albedo_color = Color.BLACK
		m.resource_name = "void_material"
		return m
	var albedo: Variant = sm.get_shader_parameter("albedo")
	if albedo is Color:
		var c: Color = albedo
		m.albedo_color = c
	var map: Variant = sm.get_shader_parameter("map")
	if map is Texture2D:
		var tex: Texture2D = map
		m.albedo_texture = tex
	if sm.shader.code.contains("cull_disabled"):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The mesh with its UVs flipped between Three's v-up (the game) and glTF's v-down.
static func _flip_uv(mesh: ArrayMesh, mat: Material) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.resource_name = mesh.resource_name
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		arrays[Mesh.ARRAY_TEX_UV] = _flipped(uv)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays)
		out.surface_set_material(s, mat)
	return out


static func _flipped(uv: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(uv.size())
	for i in uv.size():
		out[i] = Vector2(uv[i].x, 1.0 - uv[i].y)
	return out


# =====================================================================
# Import (model F)
# =====================================================================

## Gives model E, built under `root`, the shapes from the glb. Returns false (with a
## warning) when the glb cannot be read; model E is then left as it is.
static func apply_shapes(root: Node3D) -> bool:
	var layout := name_parts(root)
	if layout == null:
		return false
	if not FileAccess.file_exists(path()):
		push_warning("Model F: %s not found; showing model E. Export it with --export-model." % path())
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(path(), state)
	if err != OK:
		push_warning("Model F: could not read %s (%s); showing model E." % [path(), error_string(err)])
		return false

	# every glb node's rest transform, relative to the root (where the model stands)
	var nodes := state.get_nodes()
	var world: Array[Transform3D] = []
	for i in nodes.size():
		world.append(_world(nodes, i))
	var origin := Transform3D.IDENTITY
	for i in nodes.size():
		if nodes[i].original_name == ROOT:
			origin = world[i].affine_inverse()
	# each joint's rest transform in model E
	var rest: Dictionary[String, Transform3D] = {}
	for joint in layout.joints:
		rest[joint] = _rest(layout.joints[joint], root)

	var meshes := state.get_meshes()
	var used: Dictionary[String, bool] = {}
	for i in nodes.size():
		var node := nodes[i]
		if node.mesh < 0 or node.mesh >= meshes.size():
			continue
		var glb_name := node.original_name
		var shape := meshes[node.mesh].mesh
		var at := origin * world[i]
		if layout.parts.has(glb_name) and not used.has(glb_name):
			used[glb_name] = true
			var mi := layout.parts[glb_name]
			var before := mi.transform
			mi.transform = rest[layout.joint_of[glb_name]].affine_inverse() * at
			mi.mesh = _mesh_from(shape, mi.mesh, before.affine_inverse() * mi.transform)
			continue
		# a part that model E does not have: a copy of one of its parts ("hood.001"), a new
		# one named after a part or joint ("hood_trim"), or under a joint in Blender
		var base := _base_name(glb_name)
		var like := base if layout.parts.has(base) else _longest_prefix(base, layout.parts.keys())
		var joint := _joint_above(nodes, i, layout)
		if joint == "":
			joint = layout.joint_of[like] if like != "" else _longest_prefix(base, layout.joints.keys())
		if joint == "":
			joint = WAIST
		var extra := MeshInstance3D.new()
		extra.name = glb_name.validate_node_name()
		extra.transform = rest[joint].affine_inverse() * at
		if like != "":
			var model := layout.parts[like]
			var model_at := rest[layout.joint_of[like]] * model.transform
			extra.mesh = _mesh_from(shape, model.mesh, model_at.affine_inverse() * at)
			extra.material_override = model.material_override
		else:
			extra.mesh = _mesh_from(shape, ArrayMesh.new(), Transform3D.IDENTITY)
			extra.material_override = _glb_mat(shape)
		extra.extra_cull_margin = 0.6
		layout.joints[joint].add_child(extra)
		push_warning("Model F: '%s' is a new part (not in model E): put on %s%s, %s."
			% [glb_name, JOINT_PREFIX, joint, ("with the look of '%s'" % like) if like != "" else "with its Blender material"])
	for part in layout.parts:
		if not used.has(part):
			layout.parts[part].visible = false  # hidden, not freed: the cloth driver may point at it
			push_warning("Model F: part '%s' is not in the glb; left out." % part)
	return true


## A glb node's transform in the glb's world.
static func _world(nodes: Array[GLTFNode], i: int) -> Transform3D:
	var t := nodes[i].xform
	var p := nodes[i].parent
	while p >= 0:
		t = nodes[p].xform * t
		p = nodes[p].parent
	return t


## A node's rest transform relative to `root`.
static func _rest(node: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != root and n != null:
		t = n.transform * t
		n = n.get_parent_node_3d()
	return t


## Blender names copies "hood.001": the name without that ending.
static func _base_name(n: String) -> String:
	var dot := n.rfind(".")
	if dot > 0 and n.substr(dot + 1).is_valid_int():
		return n.substr(0, dot)
	return n


static func _longest_prefix(n: String, names: Array) -> String:
	var best := ""
	for k: String in names:
		if n.begins_with(k) and k.length() > best.length():
			best = k
	return best


## The nearest joint above glb node i, by name ("" if none).
static func _joint_above(nodes: Array[GLTFNode], i: int, layout: Layout) -> String:
	var p := nodes[i].parent
	while p >= 0:
		var joint := nodes[p].original_name.trim_prefix(JOINT_PREFIX)
		if nodes[p].original_name.begins_with(JOINT_PREFIX) and layout.joints.has(joint):
			return joint
		p = nodes[p].parent
	return ""


## The game mesh for a glb shape: its positions, normals, UVs (flipped back to v-up),
## UV2 and colors. An attribute the glb lost is taken from the nearest vertex of the
## part's old mesh (`old`; `to_old` maps the new mesh's space into the old one's).
static func _mesh_from(shape: ImporterMesh, old: Mesh, to_old: Transform3D) -> ArrayMesh:
	var old_arrays := old.surface_get_arrays(0) if old.get_surface_count() > 0 else []
	var out := ArrayMesh.new()
	out.resource_name = shape.resource_name
	for s in shape.get_surface_count():
		if shape.get_surface_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var src := shape.get_surface_arrays(s)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var pos: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
		if src[Mesh.ARRAY_NORMAL] != null:
			arrays[Mesh.ARRAY_NORMAL] = src[Mesh.ARRAY_NORMAL]
		var nearest := PackedInt32Array()
		for a: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			if src[a] != null:
				arrays[a] = src[a]
			elif old_arrays.size() > a and old_arrays[a] != null:
				if nearest.is_empty():
					var old_pos: PackedVector3Array = old_arrays[Mesh.ARRAY_VERTEX]
					nearest = _nearest(pos, to_old, old_pos)
				arrays[a] = _pick(old_arrays[a], nearest)
		if src[Mesh.ARRAY_TEX_UV] != null:
			var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
			arrays[Mesh.ARRAY_TEX_UV] = _flipped(uv)  # the old mesh's UVs are v-up already
		if arrays[Mesh.ARRAY_NORMAL] == null:
			var st := SurfaceTool.new()
			st.create_from_arrays(arrays)
			st.generate_normals()
			arrays = st.commit_to_arrays()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## For each new vertex, the index of the nearest old one.
static func _nearest(pos: PackedVector3Array, to_old: Transform3D, old: PackedVector3Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p in pos:
		var q := to_old * p
		var best := 0
		var best_d := INF
		for j in old.size():
			var d := q.distance_squared_to(old[j])
			if d < best_d:
				best_d = d
				best = j
		out.append(best)
	return out


static func _pick(values: Variant, idx: PackedInt32Array) -> Variant:
	if values is PackedVector2Array:
		var v2: PackedVector2Array = values
		var out2 := PackedVector2Array()
		for i in idx:
			out2.append(v2[i])
		return out2
	var col: PackedColorArray = values
	var out := PackedColorArray()
	for i in idx:
		out.append(col[i])
	return out


## A game material from a new part's Blender material: its texture or color, lit like
## the body, both sides drawn.
static func _glb_mat(shape: ImporterMesh) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Mats.LIT_CLOTH
	var src := shape.get_surface_material(0) as BaseMaterial3D if shape.get_surface_count() > 0 else null
	if src != null:
		m.set_shader_parameter("albedo", src.albedo_color)
		if src.albedo_texture != null:
			m.set_shader_parameter("use_map", true)
			m.set_shader_parameter("map", src.albedo_texture)
	return m
