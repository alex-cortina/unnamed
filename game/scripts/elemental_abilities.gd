class_name ElementalAbilities
extends Node3D
## Run-scoped loadout with independent spell, weapon and dash slots.

class Mote:
	var mesh: MeshInstance3D
	var age := 0.0
	var life := 0.0
	var velocity := Vector3.ZERO
	var size := 0.1
	var ring := false

var wizard: Wizard
var caster: Caster
var stage: Stage
var fire: ParticlePool
var spell_element: StringName = &""
var weapon_element: StringName = &""
var dash_element: StringName = &""
var ranks: Dictionary[String, int] = {}
var _cooldown := 0.0
var _cast_delay := -1.0
var _cast_element: StringName = &""
var _cast_aim := Vector3.ZERO
var _dash_active := false
var _dash_from := Vector3.ZERO
var _dash_hits: Dictionary[int, bool] = {}
var _ward := 0.0
var _ward_time := 0.0
var _motes: Array[Mote] = []
var _cursor := 0
var _materials: Dictionary[StringName, ShaderMaterial] = {}
var _sphere: Mesh
var _ring_mesh: Mesh
var _blade_emit := 0.0

func _ready() -> void:
	name = "ElementalAbilities"
	if PrisonRun.active:
		spell_element = PrisonRun.elements.get(&"spell", &"")
		weapon_element = PrisonRun.elements.get(&"weapon", &"")
		dash_element = PrisonRun.elements.get(&"dash", &"")
		ranks.assign(PrisonRun.ability_ranks)
	wizard.dash_started.connect(_start_dash)
	caster.effects.blast_occurred.connect(_fire_impact)
	_sphere = Geo.icosahedron().to_mesh()
	_ring_mesh = Geo.ring(0.85, 1.0, 32).transformed(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)).to_mesh()
	for element in ElementCatalog.ELEMENTS:
		var color := ElementCatalog.color(element)
		_materials[element] = Mats.additive(Vector3(color.r, color.g, color.b) * 1.8)
	for _i in 256:
		var particle := Mote.new()
		particle.mesh = MeshInstance3D.new()
		particle.mesh.mesh = _sphere
		particle.mesh.visible = false
		particle.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(particle.mesh)
		_motes.append(particle)

func rank_of(element: StringName, slot: StringName) -> int:
	return ranks.get(String(element) + "_" + String(slot), 0)

func power(element: StringName, slot: StringName) -> float:
	return 1.0 + 0.25 * maxi(0, rank_of(element, slot) - 1)

func equip(element: StringName, slot: StringName) -> void:
	if not ElementCatalog.ELEMENTS.has(element) or not ElementCatalog.SLOTS.has(slot):
		return
	var key := String(element) + "_" + String(slot)
	ranks[key] = rank_of(element, slot) + 1
	match slot:
		&"spell":
			caster.cancel_charge()
			caster._rock_buffer = 0.0
			spell_element = element
		&"weapon": weapon_element = element
		&"dash": dash_element = element
	if PrisonRun.active:
		PrisonRun.elements[slot] = element
		PrisonRun.ability_ranks.assign(ranks)
	burst(wizard.position + Vector3.UP, element, 18)

func press_cast() -> void:
	if wizard.health <= 0.0 or get_tree().paused:
		return
	if spell_element == &"":
		caster.throw_rock()
		return
	if spell_element == &"fire":
		caster.start_charge()
		return
	if _cooldown > 0.0 or _cast_delay >= 0.0 or wizard.dodging() or caster._rock_pending:
		return
	var cost := 20.0
	match spell_element:
		&"cold": cost = 24.0
		&"lightning", &"holy": cost = 30.0
		&"life": cost = 35.0
	if wizard.mana < cost:
		return
	wizard.mana -= cost
	_cooldown = 0.75 if spell_element != &"life" else 1.0
	_cast_delay = Wizard.THROW_RELEASE
	_cast_element = spell_element
	_cast_aim = caster.camera_rig.aim_point
	caster.throw_t = 0.0
	wizard.begin_throw()

func release_cast() -> void:
	if spell_element == &"fire":
		caster.release_charge()

func foes() -> Array[Zombie]:
	var result: Array[Zombie] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node is Zombie and not (node as Zombie)._dead and (node as Zombie)._state != Zombie.State.SPAWN:
			result.append(node as Zombie)
	return result

func _cast(element: StringName, aim: Vector3) -> void:
	var origin := wizard.position
	var direction := Vector3(aim.x - origin.x, 0, aim.z - origin.z).normalized()
	if direction.is_zero_approx():
		direction = Vector3(sin(wizard.yaw), 0, cos(wizard.yaw))
	var multiplier := power(element, &"spell")
	match element:
		&"water":
			for zombie in foes():
				var offset := zombie.position - origin
				if offset.length() < 7.0 and (offset.length() < 1.0 or direction.dot(offset.normalized()) > 0.55):
					zombie.element_hit(30.0 * multiplier, element)
					zombie.push_away(origin, 2.2)
			for i in 7:
				beam(origin + Vector3.UP * 0.6, origin + direction.rotated(Vector3.UP, (float(i) - 3.0) * 0.17) * 6.0 + Vector3.UP * 0.6, element)
		&"cold":
			var end := origin + direction * 10.0
			var nearest: Zombie
			var distance := 11.0
			for zombie in foes():
				var along := (zombie.position - origin).dot(direction)
				var close := Geometry3D.get_closest_point_to_segment(zombie.position, origin, end)
				if along > 0.0 and along < distance and zombie.position.distance_to(close) < 0.9:
					nearest = zombie
					distance = along
			if nearest != null:
				end = nearest.position
				nearest.element_hit(60.0 * multiplier, element)
			beam(origin + Vector3.UP, end + Vector3.UP, element)
		&"lightning":
			var candidates := foes()
			var from := origin
			for jump in 3:
				var nearest: Zombie
				var distance := 10.0 if jump == 0 else 4.5
				for zombie in candidates:
					var d := zombie.position.distance_to(from)
					if jump == 0 and direction.dot((zombie.position - origin).normalized()) < 0.35:
						continue
					if d < distance:
						distance = d
						nearest = zombie
				if nearest == null:
					break
				beam(from + Vector3.UP, nearest.position + Vector3.UP, element)
				nearest.element_hit((75.0 - 20.0 * float(jump)) * multiplier, element)
				from = nearest.position
				candidates.erase(nearest)
		&"life":
			_heal(30.0 * multiplier)
			area(origin, 3.0, 40.0 * multiplier, element)
		&"holy":
			var at := origin + direction * minf(origin.distance_to(aim), 10.0)
			if stage is LowPolyPrison:
				at = (stage as LowPolyPrison)._clip_to_floor(at)
			beam(at + Vector3.UP * 6.0, at, element)
			area(at, 2.5, 85.0 * multiplier, element)

func _fire_impact(at: Vector3, charge: float) -> void:
	if rank_of(&"fire", &"spell") > 0:
		area(at, 1.2 + 3.4 * charge, (45.0 + 105.0 * charge) * power(&"fire", &"spell"), &"fire")

func area(at: Vector3, radius: float, damage: float, element: StringName) -> void:
	for zombie in foes():
		if Vector2(zombie.position.x - at.x, zombie.position.z - at.z).length() <= radius:
			zombie.element_hit(damage, element)
	ring(at, radius, element)
	burst(at + Vector3.UP * 0.4, element, 22)

func weapon_hit(zombie: Zombie) -> void:
	if weapon_element == &"":
		return
	var multiplier := power(weapon_element, &"weapon")
	var damage := 10.0
	match weapon_element:
		&"fire": damage = 12.0
		&"water":
			damage = 8.0
			wizard.mana = minf(wizard.max_mana, wizard.mana + 2.0 * multiplier)
			zombie.push_away(wizard.position, 0.6)
		&"life":
			damage = 8.0
			_heal(4.0 * multiplier)
		&"holy": damage = 20.0
	zombie.element_hit(damage * multiplier, weapon_element)
	burst(zombie.position + Vector3.UP, weapon_element, 9)
	if weapon_element == &"lightning":
		for other in foes():
			if other != zombie and other.position.distance_to(zombie.position) < 3.0:
				other.element_hit(18.0 * multiplier, &"lightning")
				beam(zombie.position + Vector3.UP, other.position + Vector3.UP, &"lightning")
				break

func _start_dash() -> void:
	_dash_active = false
	if dash_element == &"":
		return
	var cost := 8.0
	if dash_element == &"lightning": cost = 10.0
	if dash_element in [&"life", &"holy"]: cost = 12.0
	if wizard.mana < cost:
		return
	wizard.mana -= cost
	_dash_active = true
	_dash_from = wizard.position
	_dash_hits.clear()
	var multiplier := power(dash_element, &"dash")
	if dash_element == &"life":
		_heal(8.0 * multiplier)
	if dash_element == &"holy":
		_ward = 25.0 * multiplier
		_ward_time = 3.0
		ring(wizard.position, 1.0, &"holy")

func absorb_damage(amount: float) -> float:
	var absorbed := minf(amount, _ward)
	_ward -= absorbed
	if absorbed > 0.0:
		burst(wizard.position + Vector3.UP, &"holy", 12)
	return amount - absorbed

func _heal(amount: float) -> void:
	if wizard.health > 0.0:
		wizard.health = minf(wizard.max_health, wizard.health + amount)

func tick(dt: float) -> void:
	_cooldown = maxf(0.0, _cooldown - dt)
	_ward_time = maxf(0.0, _ward_time - dt)
	if _ward_time <= 0.0: _ward = 0.0
	if _cast_delay >= 0.0:
		_cast_delay -= dt
		if _cast_delay < 0.0:
			_cast(_cast_element, _cast_aim)
	if _dash_active:
		for zombie in foes():
			var near := Geometry3D.get_closest_point_to_segment(zombie.position, _dash_from, wizard.position)
			if not _dash_hits.has(zombie.get_instance_id()) and zombie.position.distance_to(near) < 1.6:
				_dash_hits[zombie.get_instance_id()] = true
				var damage := 35.0 if dash_element == &"fire" else (45.0 if dash_element == &"lightning" else 25.0)
				if dash_element != &"life": zombie.element_hit(damage * power(dash_element, &"dash"), dash_element)
				if dash_element == &"water": zombie.push_away(wizard.position, 1.4)
		beam(_dash_from + Vector3.UP * 0.2, wizard.position + Vector3.UP * 0.2, dash_element)
		_dash_from = wizard.position
		_dash_active = wizard.dodging()
	if weapon_element != &"" and wizard._skinned != null and wizard._skinned.sword_out():
		_blade_emit += dt * 45.0
		var blade := wizard._skinned.blade_points()
		while _blade_emit >= 1.0:
			_blade_emit -= 1.0
			var at := blade[0].lerp(blade[1], randf())
			mote(at, Vector3.UP * 0.45, 0.3, 0.07, weapon_element)
			if weapon_element == &"fire": fire.spawn(at, Vector3.UP * 0.7, 0.35, 0.16, 0.025, ParticlePool.Ramp.FIRE)
	for item in _motes:
		if item.life <= 0.0: continue
		item.age += dt
		if item.age >= item.life:
			item.life = 0.0
			item.mesh.visible = false
			continue
		item.mesh.position += item.velocity * dt
		var fraction := item.age / item.life
		item.mesh.scale = Vector3.ONE * item.size * (lerpf(0.4, 1.0, fraction) if item.ring else (1.0 - fraction))

func mote(at: Vector3, velocity: Vector3, life: float, size: float, element: StringName, is_ring := false) -> void:
	if _motes.is_empty(): return
	var item := _motes[_cursor]
	_cursor = (_cursor + 1) % _motes.size()
	item.mesh.mesh = _ring_mesh if is_ring else _sphere
	item.mesh.material_override = _materials[element]
	item.mesh.position = at
	item.mesh.visible = true
	item.mesh.scale = Vector3.ONE * size
	item.age = 0.0
	item.life = life
	item.velocity = velocity
	item.size = size
	item.ring = is_ring

func burst(at: Vector3, element: StringName, count: int) -> void:
	for _i in count:
		mote(at, U.random_unit() * randf_range(0.5, 2.5), 0.5, randf_range(0.05, 0.13), element)

func ring(at: Vector3, radius: float, element: StringName) -> void:
	mote(Vector3(at.x, 0.08, at.z), Vector3.ZERO, 0.4, radius, element, true)

func beam(from: Vector3, to: Vector3, element: StringName) -> void:
	var count := maxi(2, int(from.distance_to(to) / 0.18))
	for i in count:
		var at := from.lerp(to, float(i) / float(count - 1))
		if element == &"lightning" and i > 0 and i < count - 1: at += U.random_unit() * 0.15
		mote(at, Vector3.UP * 0.2, 0.3, 0.075, element)
		if element == &"fire": fire.spawn(at, Vector3.UP * 0.8, 0.45, 0.3, 0.025, ParticlePool.Ramp.FIRE)
