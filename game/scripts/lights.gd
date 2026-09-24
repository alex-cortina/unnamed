class_name Lights
extends RefCounted
## Point lights that behave like the sketch's THREE.PointLight(color, intensity, distance, decay 2).
## Godot's omni light uses the same windowed inverse-square falloff; its energy is
## multiplied by PI internally, so the sketch's intensity maps to intensity / PI.


## Every point light in the scene, so the self-lit mist can light itself the same way.
static var all: Array[OmniLight3D] = []


static func energy(three_intensity: float) -> float:
	return three_intensity / PI


static func omni(hex: int, three_intensity: float, distance: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Mats.srgb(hex)
	l.light_energy = energy(three_intensity)
	l.omni_range = distance
	l.omni_attenuation = 2.0
	l.light_specular = 0.0
	l.shadow_enabled = false
	all.append(l)
	return l


## Feed the current point lights to a mist material (see mist.gdshader).
static func write_to(mat: ShaderMaterial) -> void:
	var pos_range := PackedVector4Array()
	var colors := PackedVector3Array()
	for l in all:
		if l.light_energy <= 0.0 or not l.is_inside_tree():
			continue
		var p := l.global_position
		pos_range.append(Vector4(p.x, p.y, p.z, l.omni_range))
		var c := l.light_color.srgb_to_linear() * (l.light_energy * PI)
		colors.append(Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("light_count", pos_range.size())
	mat.set_shader_parameter("light_pos_range", pos_range)
	mat.set_shader_parameter("light_color", colors)
