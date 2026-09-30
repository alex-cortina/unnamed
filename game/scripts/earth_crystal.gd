class_name EarthCrystal
extends Node3D
## The spell reward's simple faceted art. UI and interaction live in EarthSpellPickup.

var _gem: Node3D
var _time := 0.0
var element: StringName = &"earth"


func _ready() -> void:
	name = String(element).capitalize() + "Crystal"
	var base_material := Mats.lambert(Mats.LIT_ROOM, 0x626953)
	var base := Mats.mesh(Geo.cylinder(0.47, 0.59, 0.18, 7), base_material, true)
	base.position.y = 0.10
	add_child(base)
	var color_hex: int = ElementCatalog.COLORS.get(element, 0xb5a260)
	var material := Mats.lambert(Mats.LIT_ROOM, color_hex)
	material.set_shader_parameter("emissive", Mats.srgb(color_hex) * 0.65)
	_gem = Node3D.new()
	_gem.position.y = 1.08
	add_child(_gem)
	var data := Geo.Data.new()
	for i in 6:
		var angle := float(i) * TAU / 6.0
		var next := float(i + 1) * TAU / 6.0
		var low_a := Vector3(cos(angle) * 0.28, -0.28, sin(angle) * 0.28)
		var low_b := Vector3(cos(next) * 0.28, -0.28, sin(next) * 0.28)
		var high_a := Vector3(cos(angle) * 0.28, 0.12, sin(angle) * 0.28)
		var high_b := Vector3(cos(next) * 0.28, 0.12, sin(next) * 0.28)
		_triangle(data, high_a, Vector3(0, 0.66, 0), high_b)
		_triangle(data, low_a, high_a, high_b)
		_triangle(data, low_a, high_b, low_b)
		_triangle(data, low_a, low_b, Vector3(0, -0.55, 0))
	_gem.add_child(Mats.mesh(data, material, true))
	var light := Lights.omni(color_hex, 5.0, 3.3)
	light.position.y = 1.2
	add_child(light)


func _triangle(data: Geo.Data, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var index := data.pos.size()
	data.add(a, normal, Vector2.ZERO)
	data.add(b, normal, Vector2.ZERO)
	data.add(c, normal, Vector2.ZERO)
	data.tri(index, index + 1, index + 2)


func _process(dt: float) -> void:
	_time += dt
	_gem.position.y = 1.08 + sin(_time * 1.7) * 0.08
	_gem.rotation.y = _time * 0.35
