class_name ElementalAbilities
extends Node3D
## Run-scoped loadout with independent spell, weapon and dash slots.

## One Frost Bolt in flight (_tick_bolts).
class Bolt:
	var node: MeshInstance3D
	var pos := Vector3.ZERO
	var dir := Vector3.FORWARD
	var travelled := 0.0

## One Tidal Wave rolling out (tidal_wave, _tick_waves).
class Wave:
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var origin := Vector3.ZERO
	var dir := Vector3.FORWARD
	var side := Vector3.RIGHT
	var length := 0.0
	var width := 0.0
	var height := 0.0
	var damage := 0.0
	var travelled := 0.0
	var foam := 0.0
	var hits: Dictionary[int, bool] = {}
	var carried: Array[Enemy] = []      # the foes riding its front ...
	var carry_side: Array[float] = []    # ... and where each is across it

class Mote:
	var mesh: MeshInstance3D
	var age := 0.0
	var life := 0.0
	var velocity := Vector3.ZERO
	var size := 0.1
	var ring := false
	var fall := 0.0  # m/s² down (Tidal Blade's drops)

const BOLT_COST := 8.0       # Frost Bolt: its mana ...
const BOLT_EVERY := 0.35     # ... one this often at most ...
const BOLT_BUFFER := 0.3     # ... a click this early remembered ...
const BOLT_DAMAGE := 20.0    # ... its damage (at rank 1), with chill ...
const BOLT_SPEED := 22.0     # ... how fast it flies (m/s) ...
const BOLT_RANGE := 12.0     # ... how far (m) ...
const BOLT_RADIUS := 0.5     # ... how near an enemy it strikes him (m) ...
const BOLT_HEIGHT := 1.2     # ... and how high it flies (m)
const COLD_EVERY := 0.45     # Cold Bolt's push: one this often at most (the user's call: "a bit slower and heavier")
const GATHER_RATE := 70.0    # ... frost motes a second drawn into his palms while the bolt gathers ...
const GATHER_REACH := Vector2(0.18, 0.34)  # ... from this far round them (m) ...
const GATHER_ORB := Vector2(0.03, 0.1)     # ... and the glow between them, growing to this size (m) by the release
const ZAP_DAMAGE := 20.0     # Lightning Bolt's strike (BOLT_ pace and cost): its damage (at rank 1; double wet) ...
const STRIKE_RADIUS := 0.5   # ... the spot it strikes (m: 1 m across; it hits a foe whose body reaches into it) ...
const ZAP_JUMP := 4.5        # ... jumping on to one more foe this near the first (m) ...
const STRIKE_SOUND := preload("res://assets/audio/spells/lightning_strike.ogg")  # ... its crack (audio) ...
const STRIKE_SOUND_DB := -16.0  # ... a big moment, but Claude's first guesses run loud
const BOLT_LAY :=Basis(Vector3.RIGHT, -PI / 2.0)  # (its shard's point, up its +Y, laid along -Z: its flight)
const WAVE_COST := 25.0     # Tidal Wave (as the boulder): its mana ...
const WAVE_GATHER := 1.0     # ... the seconds he gathers it, walking slowly, before it rolls out ...
const WAVE_COOLDOWN := 1.2   # ... the seconds from one to the next ...
const WAVE_LENGTH := 4.0     # ... how far it rolls (m), carrying the foes it catches ...
const WAVE_WIDTH := 3.0      # ... how wide it ends (m) ...
const WAVE_HEIGHT := 1.2     # ... how tall (m) ...
const WAVE_DAMAGE := 30.0    # ... and how hard it hits (at rank 1)
const WAVE_SPEED := 10.0     # m/s it rolls
const WAVE_RISE := 0.15                   # of its way, rising to its height
const WAVE_FOAM := 45.0                   # foam puffs a second, a metre of its width
const CRIT_CHANCE := 0.05
const CRIT_BONUS := 0.5
const GLINT_EVERY := 2.0  # s: Sharpened Blade's glint runs down the blade this often ...
const GLINT_RUN := 0.35   # ... taking this long, base to tip
const HOLY_HALO := 0.03  # m: Hallowed Blade's halo stands this far out from the blade
const WATER_FORM_MANA := 2.0      # Water Form: mana each dash gives
const WATER_FORM_SPLASH := 120.0  # Water Form: drops flung off him a second as he dashes
const WINTER_DAMAGE := 20.0  # Winter Form: its gust's damage (at rank 1) ...
const WINTER_REACH := 2.5    # ... to every foe this close to his path (m)
const WINTER_GUST := 110.0
const PHOENIX_FLAMES := 140.0       # Phoenix Form: its aura's flames a second, as he dashes ...
const SHOCK_RATE := 110.0          # Lightning Dash: sparks off his body a second as he dashes
const PHOENIX_REACH :=1.6          # ... setting foes this close to his path alight (m), its ring of fire there ...
const PHOENIX_RING_FLAMES := 260.0  # ... that ring's flames a second ...
const PHOENIX_SPAN := 1.3          # ... each wing reaching this far out from his shoulder (m) ...
const WING_OPEN := 0.05             # ... unfolding this fast as the dash starts ...
const WING_CLOSE := 0.18            # ... and folding away this fast after it
const STORM_AFTER :=1.0     # s: its blizzard lasts this long after the dash ...
const STORM_FADE := 0.4      # ... dying down over the last this many seconds
const STORM_RADIUS := 2.5    # m: round him
const STORM_FLAKES := 1100.0  # snowflakes a second, at full
const STORM_MIST := 60.0    # puffs of mist a second, at full
const WINTER_GHOST :=Vector3(0.2, 0.42, 0.65)  # its afterimages: pale icy blue   # its streaks of wind a second
const SERAPH_WARD :=25.0    # Seraph Form: the damage its barrier soaks up (at rank 1) ...
const SERAPH_TIME := 1.5    # ... for at most this long from the dash's start
const SERAPH_COOLDOWN := 3.0  # s: one barrier this often, counted from when it comes up (a dash before: plain)
const SERAPH_RADIUS := 1.1  # m: its bubble round him
const SPIRIT_GHOST :=Vector3(0.06, 0.5, 0.1)  # Spirit Form's afterimages: faint green
const DIAMOND_HOLD := 0.2# s: Diamond Form lasts this long after the dash ends (the user's call: "it'll feel better")
const STONE_IN := 0.04  # s: Diamond Form's body turns to stone this fast as the dash starts ...
const STONE_OUT := 0.15  # ... and back to flesh this fast after it
const SPARK_EVERY :=Vector2(0.12, 0.4)  # s: Storm Blade throws a spark off the blade every this long (random)
const FLAME_RATE := 45.0  # Flame Blade's flames rising off the blade per second
const MIST_RATE := 24.0  # Frost Blade's cold mist: puffs off the blade per second, sinking
const SPLASH_RATE := 150.0  # Tidal Blade's drops flung off the blade per second while a swing cuts

var wizard: Wizard
var caster: Caster
var stage: Stage
var fire: ParticlePool
var smoke: ParticlePool
var spell_element: StringName = &""
var weapon_element: StringName = &""
var dash_element: StringName = &""
var special_element: StringName = &""  # (the special, key E: none is the sword special; lightning's Lightning Rod)
var special_spell_element: StringName = &""  # (the special spell, hidden: only water has one, Maelstrom)
var _maelstrom: Maelstrom
var _rod: LightningRod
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
var _glint_t := 0.0
var _waves: Array[Wave] = []
var _bolts: Array[Bolt] = []
var _bolt_shard: Mesh
var _bolt_wait := 0.0
var _bolt_buffer := 0.0
var _bolt_delay := -1.0
var _gather_orb: MeshInstance3D  # Cold Bolt's glow between his palms as it gathers
var _gather_acc := 0.0
var _zap_sound: AudioStreamPlayer
var _sky: SkyStrike
var _strike_spot := Vector3.ZERO  # where Lightning Bolt strikes: the spot under the mouse at the click
var _bolt_element: StringName = &"cold"  # (the bolt's spell: Cold Bolt or Lightning Bolt)
var _gather_left := 0.0  # s of Tidal Wave's gathering left (0: not gathering)
var _gather_arm := false
var _wave_since := 99.0
var _wave_sheet: Mesh
var _glint_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _holy_mat: ShaderMaterial  # (its next_pass: the halo)
var _frost_mat: ShaderMaterial
var _fire_mat: ShaderMaterial
var _storm_mat: ShaderMaterial
var _spark_t := 0.0
var _stone := 0.0  # how much his body is stone, and water (_tick_forms)
var _water := 0.0
var _spirit := 0.0
var _seraph := 0.0
var _winter := 0.0  # Winter Form's frost on his body (the actor shader's `chill`, as a chilled zombie's)
var _gust_emit := 0.0
var _flame_emit := 0.0
var _shock_emit := 0.0
var _ring_emit := 0.0
var _ring_t := 0.0
var _wings: Node3D  # Phoenix Form's wings (_tick_wings), made the first time
var _wing_mat: ShaderMaterial
var _wing_open := 0.0
var _storm_left := 0.0  # s of Winter Form's blizzard left (_tick_storm)
var _flake_emit := 0.0
var _storm_mist := 0.0
var _seraph_wait := 0.0     # s until Seraph Form's next barrier (SERAPH_COOLDOWN)
var _seraph_dash := false   # this dash raised a barrier (its gold body shows)
var _barrier: MeshInstance3D  # Seraph Form's bubble (_tick_barrier), made the first time
var _barrier_strength := 0.0
var _barrier_flash := 0.0
var _splash_emit := 0.0
var _diamond_left := 0.0  # s Diamond Form still holds after its dash (DIAMOND_HOLD)
var _body_meshes: Array[MeshInstance3D] = []
var _ghost_meshes: Array[MeshInstance3D] = []  # Spirit Form's: the body and its face void, not the sword
var _spirit_mat: ShaderMaterial  # Spirit Form's see-through body: depth only, its next_pass the green
var _mist_emit := 0.0
var _last_blade := PackedVector3Array()  # the blade's [base, tip] last frame (Tidal Blade's drops fly with its swing)

func _ready() -> void:
	name = "ElementalAbilities"
	if PrisonRun.active:
		spell_element = PrisonRun.elements.get(&"spell", &"")
		weapon_element = PrisonRun.elements.get(&"weapon", &"")
		dash_element = PrisonRun.elements.get(&"dash", &"")
		special_element = PrisonRun.elements.get(&"special", &"")
		if ElementCatalog.SPECIAL_SPELLS_ON:
			special_spell_element = PrisonRun.elements.get(&"special_spell", &"")
		ranks.assign(PrisonRun.ability_ranks)
	wizard.dash_started.connect(_start_dash)
	caster.effects.blast_occurred.connect(_fire_impact)
	_glint_mat = ShaderMaterial.new()
	_glint_mat.shader = preload("res://shaders/blade_glint.gdshader")
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = preload("res://shaders/blade_water.gdshader")
	_maelstrom = Maelstrom.new()
	_maelstrom.abilities = self
	add_child(_maelstrom)
	_rod = LightningRod.new()
	_rod.abilities = self
	add_child(_rod)
	_zap_sound = AudioStreamPlayer.new()
	_zap_sound.stream = STRIKE_SOUND
	_zap_sound.volume_db = STRIKE_SOUND_DB
	_zap_sound.max_polyphony = 3
	add_child(_zap_sound)
	_sky = SkyStrike.new()
	add_child(_sky)
	_spirit_mat = ShaderMaterial.new()
	_spirit_mat.shader = preload("res://shaders/spirit_ghost_depth.gdshader")
	_spirit_mat.render_priority = 1
	var spirit_green := ShaderMaterial.new()
	spirit_green.shader = preload("res://shaders/spirit_ghost.gdshader")
	spirit_green.render_priority = 2
	_spirit_mat.next_pass = spirit_green
	_storm_mat = ShaderMaterial.new()
	_storm_mat.shader = preload("res://shaders/blade_storm.gdshader")
	_fire_mat = ShaderMaterial.new()
	_fire_mat.shader = preload("res://shaders/blade_fire.gdshader")
	_frost_mat = ShaderMaterial.new()
	_frost_mat.shader = preload("res://shaders/blade_frost.gdshader")
	_holy_mat = ShaderMaterial.new()
	_holy_mat.shader = preload("res://shaders/blade_holy.gdshader")
	var halo := ShaderMaterial.new()
	halo.shader = _holy_mat.shader
	halo.set_shader_parameter(&"shell", HOLY_HALO)
	_holy_mat.next_pass = halo
	_sphere = Geo.icosahedron().to_mesh()
	_ring_mesh = Geo.ring(0.85, 1.0, 32).transformed(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)).to_mesh()
	var colored: Array[StringName] = ElementCatalog.ELEMENTS.duplicate()
	colored.append(&"earth")
	for element in colored:
		var color := ElementCatalog.color(element)
		_materials[element] = Mats.additive(Vector3(color.r, color.g, color.b) * 1.8)
	_materials[&"splash"] = Mats.additive(Vector3(0.2, 0.5, 1.1))  # (Tidal Blade's drops: bluer than water's motes)
	_materials[&"ember"] = Mats.additive(Vector3(0.9, 0.22, 0.03))  # (Phoenix Form's rings: orange, not fire's white-hot)
	for _i in 512:  # (room for Lightning Dash's sparks and Winter Form's gust at once)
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
	var earth := element == &"earth" and (slot == &"weapon" or slot == &"dash")  # (Sharpened Blade, Diamond Form)
	if not earth and (not ElementCatalog.ELEMENTS.has(element) or not ElementCatalog.slots_of(element).has(slot)):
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
		&"special": special_element = element
		&"special_spell": special_spell_element = element
	if PrisonRun.active:
		PrisonRun.elements[slot] = element
		PrisonRun.ability_ranks.assign(ranks)
	burst(wizard.position + Vector3.UP, element, 18)

## The element on `slot` now (&"" for none).
func held(slot: StringName) -> StringName:
	match slot:
		&"spell": return spell_element
		&"weapon": return weapon_element
		&"dash": return dash_element
		&"special": return special_element
		&"special_spell": return special_spell_element
	return &""

## The E press (Main.SPECIAL_KEY): the special held (Lightning Rod: lightning), or the sword special with none.
func press_special() -> void:
	if special_element == &"lightning":
		if wizard.health <= 0.0 or get_tree().paused:
			return
		_rod.press(caster.camera_rig.aim_point)
		return
	wizard.request_special()

## True while the sword is away from his hand (Lightning Rod: thrown, or stuck in the ground, or just called back into
## it): no sword attacks.
func sword_away() -> bool:
	return _rod != null and _rod.blocks_swing()


## The attack click while the sword is away (Lightning Rod): calls it back, if it is stuck.
func recall_sword() -> void:
	if _rod != null:
		_rod.recall()

## The special spell's press, if one is held (Maelstrom: water; hidden, nothing calls it now). Not while he swings
## (ignored, as the spells).
func press_special_spell() -> void:
	if wizard.health <= 0.0 or get_tree().paused or wizard.sword_busy():
		return
	if special_spell_element == &"water":
		_maelstrom.press(caster.camera_rig.aim_point)

## True while a special spell's cast holds him still.
func rooted() -> bool:
	return _maelstrom != null and _maelstrom.casting()

## Undoes one equip (the F1 menu's right-click): one rank less; at none, it leaves its slot if it holds it.
func rank_down(element: StringName, slot: StringName) -> void:
	var key := String(element) + "_" + String(slot)
	var rank := rank_of(element, slot) - 1
	if rank > 0:
		ranks[key] = rank
	else:
		ranks.erase(key)
		match slot:
			&"spell":
				if spell_element == element:
					caster.cancel_charge()
					spell_element = &""
			&"weapon": if weapon_element == element: weapon_element = &""
			&"dash": if dash_element == element: dash_element = &""
			&"special": if special_element == element: special_element = &""
			&"special_spell": if special_spell_element == element: special_spell_element = &""
	if PrisonRun.active:
		PrisonRun.elements[slot] = held(slot)
		PrisonRun.ability_ranks.assign(ranks)

func press_cast() -> void:
	if wizard.health <= 0.0 or get_tree().paused or wizard.sword_busy():  # (no spells while he swings: ignored, not remembered)
		return
	if spell_element == &"":
		caster.throw_rock()
		return
	if spell_element == &"fire":
		caster.start_charge()
		return
	if spell_element == &"water":
		_start_gather()
		return
	if spell_element == &"cold" or spell_element == &"lightning":  # (Cold Bolt: the toss; Lightning Bolt: the jab)
		_bolt_buffer = BOLT_BUFFER
		_try_bolt()
		return
	if _cooldown > 0.0 or _cast_delay >= 0.0 or wizard.dodging() or caster._rock_pending:
		return
	var cost := 20.0
	match spell_element:
		&"holy": cost = 30.0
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

## Cold Bolt (the user's design): each click he pushes a bolt of ice out with both hands (ModelH's "push" cast, "a mini
## kamehameha"); it gathers between his palms (_gather) and leaves them as the push is at its fastest
## (ModelH.PUSH_RELEASE) toward the aim: BOLT_COST each, one every COLD_EVERY s; a click too early is remembered
## (BOLT_BUFFER), so held spam pushes at that pace. (Lightning Bolt: the jab, every BOLT_EVERY s.)
func _try_bolt() -> void:
	if wizard.sword_busy():  # (a click remembered from before the swing is dropped: no spells while he swings)
		_bolt_buffer = 0.0
		return
	if _bolt_buffer <= 0.0 or _bolt_wait > 0.0 or wizard.dodging() or caster._rock_pending or caster.charging:
		return
	if wizard.mana < BOLT_COST:
		_bolt_buffer = 0.0
		return
	wizard.mana -= BOLT_COST
	_bolt_buffer = 0.0
	_bolt_wait = BOLT_EVERY
	_bolt_element = spell_element
	if spell_element == &"lightning":  # (its own cast: the left fist jabs out and the bolt strikes at full reach)
		_bolt_delay = Wizard.ModelH.CAST_RELEASE
		_strike_spot = caster.camera_rig.aim_point
		wizard.begin_cast(&"lightning")
		return
	# (Cold Bolt: both hands push it out, the sword gone from his hand: he goes back to his unarmed moves)
	_bolt_wait = COLD_EVERY
	_bolt_delay = Wizard.ModelH.PUSH_RELEASE
	wizard.put_sword_away()
	wizard.begin_cast(&"push")

func _tick_bolts(dt: float) -> void:
	_bolt_wait = maxf(0.0, _bolt_wait - dt)
	_bolt_buffer -= dt
	if spell_element == &"cold" or spell_element == &"lightning":
		_try_bolt()
	_gather(dt)
	if _bolt_delay >= 0.0:
		_bolt_delay -= dt
		if _bolt_delay < 0.0:
			var aim := caster.camera_rig.aim_point
			var dir := Vector3(aim.x - wizard.position.x, 0.0, aim.z - wizard.position.z)
			dir = dir.normalized() if dir.length() > 0.3 else Vector3(sin(wizard.yaw), 0.0, cos(wizard.yaw))
			if _bolt_element == &"lightning":
				_strike(_strike_spot)
			else:
				_throw_bolt(dir)
	var flying: Array[Bolt] = _bolts.duplicate()
	for bolt in flying:
		var last := bolt.pos
		bolt.pos += bolt.dir * BOLT_SPEED * dt
		bolt.travelled += BOLT_SPEED * dt
		bolt.node.global_transform = Transform3D(Basis.looking_at(bolt.dir) * BOLT_LAY, bolt.pos)
		mote(bolt.pos, -bolt.dir * 0.5 + U.random_unit() * 0.3, 0.25, 0.05, &"cold")
		var struck: Enemy = null
		for foe in foes():
			var near := Geometry3D.get_closest_point_to_segment(Vector3(foe.position.x, BOLT_HEIGHT, foe.position.z), last, bolt.pos)
			if Vector2(near.x - foe.position.x, near.z - foe.position.z).length() < BOLT_RADIUS:
				struck = foe
				break
		var gone := struck != null or bolt.travelled >= BOLT_RANGE
		if not gone and stage != null and not stage.contains_projectile(bolt.pos, 0.1):
			gone = true
		if struck != null:
			struck.element_hit(BOLT_DAMAGE * power(&"cold", &"spell"), &"cold", power(&"cold", &"spell"))
		if gone:
			burst(bolt.pos, &"cold", 14)
			ring(Vector3(bolt.pos.x, 0.0, bolt.pos.z), 0.5, &"cold")
			bolt.node.queue_free()
			_bolts.erase(bolt)

## Frost Bolt's bolt leaves the hand along `dir` (it flies: _tick_bolts).
func _throw_bolt(dir: Vector3) -> void:
	var bolt := Bolt.new()
	bolt.pos = wizard.palms()  # (between his pushing palms ...)
	if Vector2(bolt.pos.x - wizard.position.x, bolt.pos.z - wizard.position.z).length() > 1.0:
		bolt.pos = wizard.position + dir * 0.5 + Vector3.UP * BOLT_HEIGHT  # (... unless the body was not posed this frame)
	bolt.dir = dir
	bolt.node = MeshInstance3D.new()
	bolt.node.mesh = _bolt_mesh()
	bolt.node.material_override = Mats.additive(Vector3(0.55, 0.95, 1.4))
	bolt.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.node.top_level = true
	add_child(bolt.node)
	_bolts.append(bolt)
	burst(bolt.pos, &"cold", 8)

## Cold Bolt gathering (until it leaves: _bolt_delay): frost motes drawn in to his palms, and a glow between them
## growing to GATHER_ORB.y.
func _gather(dt: float) -> void:
	var on := _bolt_delay >= 0.0 and _bolt_element == &"cold"
	if _gather_orb == null:
		if not on:
			return
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 12
		sphere.rings = 6
		_gather_orb = MeshInstance3D.new()
		_gather_orb.mesh = sphere
		_gather_orb.material_override = Mats.additive(Vector3(0.55, 0.95, 1.4))
		_gather_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gather_orb.top_level = true
		add_child(_gather_orb)
	_gather_orb.visible = on
	if not on:
		return
	var at := wizard.palms()
	var k := clampf(1.0 - _bolt_delay / Wizard.ModelH.PUSH_RELEASE, 0.0, 1.0)
	_gather_orb.global_position = at
	_gather_orb.scale = Vector3.ONE * lerpf(GATHER_ORB.x, GATHER_ORB.y, k * k)
	_gather_acc += GATHER_RATE * dt
	while _gather_acc >= 1.0:
		_gather_acc -= 1.0
		var off := U.random_unit() * randf_range(GATHER_REACH.x, GATHER_REACH.y)
		var life := randf_range(0.1, 0.16)
		mote(at + off, -off / life, life, randf_range(0.025, 0.05), &"cold")

## Lightning Bolt's strike (the user's design): wherever he cast it (the spot under the mouse at the click), a bolt
## strikes down from the sky (SkyStrike) the moment his jabbing fist is fully out. It hits the foe nearest the spot whose
## body reaches into it (STRIKE_RADIUS; Zombie.BODY_RADIUS) for ZAP_DAMAGE (double on a wet foe: element_hit), then it
## jumps to the nearest other foe within ZAP_JUMP for the same. Nothing there: it strikes the ground.
func _strike(at: Vector3) -> void:
	var spot := Vector3(at.x, 0.0, at.z)
	_zap_sound.pitch_scale = randf_range(0.95, 1.05)
	_zap_sound.play()
	_sky.strike(spot)
	_zap_sparks(spot + Vector3.UP * 0.1, 18)  # (sparks only: SkyStrike's ground streaks mark the spot, no circle)
	_zap_sparks(wizard.left_hand.global_position, 6)  # (a crackle at his fist)
	var struck: Enemy = null
	var nearest := STRIKE_RADIUS + Zombie.BODY_RADIUS
	for foe in foes():
		var d := Vector2(foe.position.x - spot.x, foe.position.z - spot.z).length()
		if d <= nearest:
			nearest = d
			struck = foe
	if struck == null:
		return
	var strength := power(&"lightning", &"spell")
	var at_foe := struck.position + Vector3.UP * 1.1
	_zap_sparks(at_foe, 12)  # (no ring: the user's call, no circle for Lightning Bolt)
	struck.element_hit(ZAP_DAMAGE * strength, &"lightning", strength)
	var next: Enemy = null
	var best := ZAP_JUMP
	for foe in foes():
		var d := foe.position.distance_to(struck.position)
		if foe != struck and d < best:
			best = d
			next = foe
	if next != null:
		var to := next.position + Vector3.UP * 1.1
		beam(at_foe, to, &"lightning")
		_zap_sparks(to, 12)
		next.element_hit(ZAP_DAMAGE * strength, &"lightning", strength)

## A strike from the sky at `spot` on the ground (Lightning Rod's): its crack, the bolt and its sparks; no damage.
func sky_strike(spot: Vector3) -> void:
	_zap_sound.pitch_scale = randf_range(0.95, 1.05)
	_zap_sound.play()
	_sky.strike(spot)
	_zap_sparks(spot + Vector3.UP * 0.1, 18)

## A zap's sparks at `at`: `count` small sparks flung out fast, falling (no flash or ring: Lightning Bolt has no circle,
## the user's call).
func _zap_sparks(at: Vector3, count: int) -> void:
	for _i in count:
		var v := U.random_unit() * randf_range(2.5, 6.0) + Vector3.UP * 1.5
		mote(at, v, randf_range(0.12, 0.25), randf_range(0.02, 0.04), &"lightning", false, 9.0)

## The bolt: a slim shard of ice, its point up its +Y (laid along its flight by BOLT_LAY).
func _bolt_mesh() -> Mesh:
	if _bolt_shard == null:
		var shard := CylinderMesh.new()
		shard.top_radius = 0.0
		shard.bottom_radius = 0.07
		shard.height = 0.6
		shard.radial_segments = 6
		shard.rings = 1
		_bolt_shard = shard
	return _bolt_shard

## Tidal Wave, gathered as the boulder is held (the user's call): a right click pays WAVE_COST and he gathers the water
## for WAVE_GATHER s, walking slowly (Caster.rock_holding: the boulder's slow walk and raised arm), a ball of water
## growing in his hand (Caster._tick_water_orb); then his arm pushes and the wave rolls out by itself. A click in
## WAVE_COOLDOWN does nothing; a dodge spills it (the mana spent).
func _start_gather() -> void:
	if _gather_left > 0.0 or _wave_since < WAVE_COOLDOWN or wizard.dodging() or wizard.mana < WAVE_COST:
		return
	wizard.mana -= WAVE_COST
	_gather_left = WAVE_GATHER
	_gather_arm = false
	_wave_since = 0.0
	caster.rock_holding = true

## 0..1 through the gathering, or -1 when he is not gathering a wave (Caster's ball of water).
func wave_gathered() -> float:
	return 1.0 - _gather_left / WAVE_GATHER if _gather_left > 0.0 else -1.0

func _tick_gather(dt: float) -> void:
	_wave_since += dt
	if _gather_left <= 0.0:
		return
	if wizard.dodging() or spell_element != &"water":  # (spilt)
		_gather_left = 0.0
		caster.rock_holding = false
		burst(wizard.position + Vector3.UP * 1.2, &"splash", 20)
		return
	_gather_left -= dt
	if not _gather_arm and _gather_left <= Wizard.THROW_RELEASE:
		_gather_arm = true  # (the arm's push starts so it lands on the release)
		caster.throw_t = 0.0
		wizard.begin_throw()
	if _gather_left <= 0.0:
		_gather_left = 0.0
		caster.rock_holding = false
		tidal_wave(caster.camera_rig.aim_point)

## Tidal Wave, released: a wall of water rolls out from him toward `aim`, WAVE_LENGTH long, WAVE_WIDTH wide and
## WAVE_HEIGHT tall; every foe its front reaches takes WAVE_DAMAGE, is wet, and is carried on its front to its end (the
## user's call), stopped by walls. It rises fast, rolls, and crashes at its end.
func tidal_wave(aim: Vector3) -> void:
	var dir := Vector3(aim.x - wizard.position.x, 0.0, aim.z - wizard.position.z)
	dir = dir.normalized() if dir.length() > 0.3 else Vector3(sin(wizard.yaw), 0.0, cos(wizard.yaw))
	var wave := Wave.new()
	wave.dir = dir
	wave.side = Vector3.UP.cross(dir)
	wave.origin = wizard.position + dir * 0.5
	wave.length = WAVE_LENGTH
	wave.width = WAVE_WIDTH
	wave.height = WAVE_HEIGHT
	wave.damage = WAVE_DAMAGE * power(&"water", &"spell")
	wave.node = MeshInstance3D.new()
	wave.node.mesh = _wave_mesh()
	wave.mat = ShaderMaterial.new()
	wave.mat.shader = preload("res://shaders/tidal_wave.gdshader")
	wave.node.material_override = wave.mat
	wave.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.node.top_level = true
	add_child(wave.node)
	_waves.append(wave)
	for _i in 30:  # (the splash it rises from)
		mote(wave.origin + U.random_unit() * 0.5, U.random_unit() * 2.0 + Vector3.UP * 2.5 + dir * 2.0, 0.5, 0.06, &"splash", false, 9.0)

## The wave's sheet, made once: across x -0.5..0.5, up its face y 0..1 (its crest curling forward, z), bowed ahead at
## its middle; UV.x across, UV.y up (shaders/tidal_wave). Scaled to each wave's width and height.
func _wave_mesh() -> Mesh:
	if _wave_sheet != null:
		return _wave_sheet
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 24
	var up := 10
	for i in across:
		for j in up:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := float(i + corner.x) / float(across)
				var t := float(j + corner.y) / float(up)
				var x := u - 0.5
				var z := 0.55 * t * t * t + 0.25 * (1.0 - 4.0 * x * x) - 0.15 * (1.0 - t)
				st.set_uv(Vector2(u, t))
				st.add_vertex(Vector3(x, t * (1.0 - 0.15 * t * t), z))
	_wave_sheet = st.commit()
	return _wave_sheet

## The waves rolling out: each front moves WAVE_SPEED, the sheet rising over its first WAVE_RISE of its way and
## crashing over its last quarter; foam and spray off its crest; every foe it passes hit once; its end, a splash.
func _tick_waves(dt: float) -> void:
	var rolling: Array[Wave] = _waves.duplicate()  # (a copy: a wave that ends leaves _waves)
	for wave in rolling:
		wave.travelled += WAVE_SPEED * dt
		var progress := minf(1.0, wave.travelled / wave.length)
		var front := wave.origin + wave.dir * wave.travelled
		var width := wave.width * (0.65 + 0.35 * progress)
		var rise := minf(1.0, progress / WAVE_RISE)
		var crash := 1.0 - smoothstep(0.75, 1.0, progress)
		var h := wave.height * rise * (0.4 + 0.6 * crash)
		wave.node.global_transform = Transform3D(Basis(wave.side * width, Vector3.UP * maxf(h, 0.01), wave.dir * maxf(h, 0.3)), front)
		wave.mat.set_shader_parameter(&"fade", crash)
		for foe in foes():
			var rel := foe.position - wave.origin
			var along := rel.dot(wave.dir)
			if wave.hits.has(foe.get_instance_id()) or along > wave.travelled + 0.4 or along < -0.6:
				continue
			if absf(rel.dot(wave.side)) > width * 0.5 + 0.4:
				continue
			wave.hits[foe.get_instance_id()] = true
			foe.element_hit(wave.damage, &"water", power(&"water", &"spell"))
			burst(foe.position + Vector3.UP, &"splash", 16)
			wave.carried.append(foe)
			wave.carry_side.append(rel.dot(wave.side))
		# the foes it caught ride its front (each where it was across it), to its end
		for k in wave.carried.size():
			var foe := wave.carried[k]
			if is_instance_valid(foe) and not foe._dead:
				foe.carry_to(wave.origin + wave.dir * (wave.travelled + 0.35) + wave.side * wave.carry_side[k])
		# foam and spray off the crest, drops thrown ahead
		if smoke != null:
			wave.foam += dt * WAVE_FOAM * width * crash
			while wave.foam >= 1.0:
				wave.foam -= 1.0
				var at := front + wave.side * randf_range(-0.45, 0.45) * width + Vector3.UP * h * 0.9 + wave.dir * h * 0.4
				smoke.spawn(at, wave.dir * randf_range(2.0, 4.0) + Vector3.UP * randf_range(0.5, 1.5), randf_range(0.4, 0.7),
					0.25, 0.7, ParticlePool.Ramp.MIST, -2.0, 1.5, 1.6)
		if randf() < dt * 40.0 * crash:
			var at := front + wave.side * randf_range(-0.45, 0.45) * width + Vector3.UP * h
			mote(at, wave.dir * randf_range(3.0, 6.0) + Vector3.UP * randf_range(1.5, 3.0), 0.5, 0.05, &"splash", false, 9.0)
		if progress < 1.0 and stage != null and not stage.contains_projectile(front + wave.dir * 0.4, 0.2):
			progress = 1.0  # (it meets a wall: it crashes there)
		if progress >= 1.0:
			for _i in 50:  # (it crashes: a splash all along its front)
				var at := front + wave.side * randf_range(-0.5, 0.5) * width + Vector3.UP * 0.3
				mote(at, U.random_unit() * 2.0 + Vector3.UP * randf_range(2.0, 4.0) + wave.dir * 1.5, randf_range(0.4, 0.7), 0.06,
					&"splash", false, 9.0)
			wave.node.queue_free()
			_waves.erase(wave)

func foes() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node is Enemy and not (node as Enemy)._dead and not (node as Enemy).spawning():
			result.append(node as Enemy)
	return result

func _cast(element: StringName, aim: Vector3) -> void:
	var origin := wizard.position
	var direction := Vector3(aim.x - origin.x, 0, aim.z - origin.z).normalized()
	if direction.is_zero_approx():
		direction = Vector3(sin(wizard.yaw), 0, cos(wizard.yaw))
	var multiplier := power(element, &"spell")
	match element:
		&"life":
			_heal(30.0 * multiplier)
			area(origin, 3.0, 40.0 * multiplier, element)
		&"holy":
			var at := origin + direction * minf(origin.distance_to(aim), 10.0)
			if stage is LowPolyPrison:
				at = (stage as LowPolyPrison)._clip_to_floor(at)
			beam(at + Vector3.UP * 6.0, at, element)
			area(at, 2.5, 85.0 * multiplier, element, multiplier)

func _fire_impact(at: Vector3, charge: float) -> void:
	if rank_of(&"fire", &"spell") > 0:
		area(at, 1.2 + 3.4 * charge, (45.0 + 105.0 * charge) * power(&"fire", &"spell"), &"fire")

func area(at: Vector3, radius: float, damage: float, element: StringName, strength := 1.0) -> void:
	for zombie in foes():
		if Vector2(zombie.position.x - at.x, zombie.position.z - at.z).length() <= radius:
			zombie.element_hit(damage, element, strength)
	ring(at, radius, element)
	burst(at + Vector3.UP * 0.4, element, 22)

## The sword's own damage for one hit. Sharpened Blade (earth): a CRIT_CHANCE crit for CRIT_BONUS more, marked by
## a burst of sand sparks (the look only: the hit's timing is the same).
func sword_damage(base: float, zombie: Enemy) -> float:
	if weapon_element != &"earth" or randf() >= CRIT_CHANCE:
		return base
	burst(zombie.position + Vector3.UP, &"earth", 30)
	ring(zombie.position, 1.2, &"earth")
	return base * (1.0 + CRIT_BONUS)

func weapon_hit(zombie: Enemy) -> void:
	if weapon_element == &"" or weapon_element == &"earth":
		return
	var multiplier := power(weapon_element, &"weapon")
	var damage := 10.0
	match weapon_element:
		&"fire": damage = 12.0
		&"water":
			damage = 8.0
			wizard.mana = minf(wizard.max_mana, wizard.mana + 2.0 * multiplier)
		&"life":
			damage = 8.0
			_heal(4.0 * multiplier)
		&"holy": damage = 20.0
	zombie.element_hit(damage * multiplier, weapon_element, multiplier)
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
	_dash_active = true  # (every dash is free: the user's call)
	_dash_from = wizard.position
	_dash_hits.clear()
	var multiplier := power(dash_element, &"dash")
	if dash_element == &"water":
		wizard.mana = minf(wizard.max_mana, wizard.mana + WATER_FORM_MANA)
	if dash_element == &"cold":
		_storm_left = Wizard.DASH_TIME + STORM_AFTER
	if dash_element == &"holy" and _seraph_wait <= 0.0:
		_ward = SERAPH_WARD * multiplier
		_ward_time = SERAPH_TIME
		_seraph_wait = SERAPH_COOLDOWN
		_seraph_dash = true
	elif dash_element == &"holy":
		_seraph_dash = false  # (the barrier is not ready: a plain dash, no gold body)

## Diamond Form: true while he dashes in it, and DIAMOND_HOLD s after (he moves freely then). Every enemy projectile
## asks this when it reaches him: true, it does not hurt him; it bounces off (deflect gives its new velocity).
func deflects() -> bool:
	return dash_element == &"earth" and (_dash_active or _diamond_left > 0.0)

## A projectile at `at` moving at `velocity` bounces off him (Diamond Form): its new velocity, straight back away
## from him at the same speed, with a burst of stone chips where it struck.
func deflect(at: Vector3, velocity: Vector3) -> Vector3:
	var away := Vector3(at.x - wizard.position.x, 0.0, at.z - wizard.position.z).normalized()
	if away.is_zero_approx():
		away = -velocity.normalized()
	burst(at, &"earth", 14)
	return away * velocity.length()

## The dash forms' looks on his body, each in over STONE_IN s as it starts and out over STONE_OUT s after: Diamond
## Form's stone and diamond (the actor shader's `stone`), Water Form's water (`water_form`), Spirit Form's faint green,
## see-through body (`spirit`).
func _tick_forms(dt: float) -> void:
	if wizard._skinned == null:
		return
	_stone = _tick_form(&"stone", _stone, deflects(), dt)
	_water = _tick_form(&"water_form", _water, _dash_active and dash_element == &"water", dt)
	_spirit = _tick_form(&"spirit", _spirit, dash_element == &"life" and wizard.dodging(), dt)
	_winter = _tick_form(&"chill", _winter, dash_element == &"cold" and wizard.dodging(), dt)
	_seraph =_tick_form(&"seraph", _seraph, dash_element == &"holy" and _seraph_dash and wizard.dodging(), dt)

func _tick_form(param: StringName, now: float, on: bool, dt: float) -> float:
	var target := 1.0 if on else 0.0
	var next := move_toward(now, target, dt / (STONE_IN if target > now else STONE_OUT))
	if next == now:
		return now
	if _body_meshes.is_empty():
		for n in wizard._skinned.find_children("*", "MeshInstance3D", true, false):
			if (n as MeshInstance3D).material_override == null:  # (not the sword's glow copy)
				_body_meshes.append(n as MeshInstance3D)
				if not String(n.get_path()).contains("/Sword/"):
					_ghost_meshes.append(n as MeshInstance3D)
		for n in wizard._skinned.find_children(WandererSkinned.FACE_VOID, "BoneAttachment3D", true, false):
			for mesh in n.find_children("*", "MeshInstance3D", true, false):
				_ghost_meshes.append(mesh as MeshInstance3D)
	if param == &"spirit":
		# Spirit Form: his body and the void in his hood (not the sword, whose overlay is its blade's enchantment)
		# hide, and spirit_ghost draws him see-through while any of it shows
		(_spirit_mat.next_pass as ShaderMaterial).set_shader_parameter(&"spirit", next)
		for mesh in _ghost_meshes:
			if is_instance_valid(mesh):
				mesh.set_instance_shader_parameter(param, next)
				if mesh.material_override == null:
					mesh.material_overlay = _spirit_mat if next > 0.0 else null
		return next
	for mesh in _body_meshes:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter(param, next)
	return next

## The dash afterimages' glow (Wizard._spawn_ghost): faint green in Spirit Form, else their own orange.
func ghost_color() -> Vector3:
	if dash_element == &"life":
		return SPIRIT_GHOST
	if dash_element == &"cold":
		return WINTER_GHOST
	return Wizard.GHOST_COLOR

## Winter Form's gust: white streaks of wind and cold mist blown out to both sides of his path, as far as it chills
## (WINTER_REACH).
func _gust(dt: float) -> void:
	var moved := wizard.position - _dash_from  # (this frame's step: _dash_from is last frame's place)
	var ahead := Vector3(moved.x, 0.0, moved.z).normalized()
	if ahead.is_zero_approx():
		return
	var side := ahead.cross(Vector3.UP)
	_gust_emit += dt * WINTER_GUST
	while _gust_emit >= 1.0:
		_gust_emit -= 1.0
		var out := side * (1.0 if randf() < 0.5 else -1.0)
		var at := wizard.position + Vector3.UP * randf_range(0.2, 1.4) + out * 0.3
		var speed := randf_range(5.0, 8.0)
		var velocity := (out + ahead * randf_range(-0.3, 0.3)) * speed
		for k in 6:  # (a streak: six motes along its way)
			mote(at - velocity.normalized() * 0.05 * k, velocity, 0.3, 0.03, &"cold")
		if smoke != null:
			# (thick, and blown as far as the gust reaches: WINTER_REACH over its life)
			var drift := (out + ahead * randf_range(-0.2, 0.2)) * WINTER_REACH * 1.6
			smoke.spawn(at, drift, randf_range(0.6, 0.9), 0.3, 1.1, ParticlePool.Ramp.MIST, -0.3, 1.2, 1.4)

## Winter Form's blizzard: from the dash's start until STORM_AFTER s after it, snow whirls round him (STORM_RADIUS
## wide, moving with him), round and outward, with thick cold mist; it dies down over its last STORM_FADE s. Every foe
## in it is chilled (no blow; a wet foe freezes). (The user could not read the dash's own 0.2 s effects: it lasts.)
func _tick_storm(dt: float) -> void:
	if _storm_left <= 0.0:
		return
	_storm_left = maxf(0.0, _storm_left - dt)
	var centre := wizard.position
	for foe in foes():
		if Vector2(foe.position.x - centre.x, foe.position.z - centre.z).length() <= STORM_RADIUS and foe.has_method(&"chill"):
			foe.call(&"chill")
	if smoke == null:
		return
	var strength := minf(1.0, _storm_left / STORM_FADE)
	_flake_emit += dt * STORM_FLAKES * strength
	while _flake_emit >= 1.0:
		_flake_emit -= 1.0
		# (each flake whirls round him, all one way, faster near him, drifting out: a vortex)
		var angle := randf() * TAU
		var r := lerpf(0.4, STORM_RADIUS, sqrt(randf()))
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var at := centre + out * r + Vector3.UP * randf_range(0.1, 2.3)
		var velocity := out * randf_range(0.3, 1.0) + Vector3.DOWN * randf_range(0.0, 0.5)
		var spin := randf_range(5.0, 8.0) * (1.4 - 0.5 * r / STORM_RADIUS)
		smoke.spawn(at, velocity, randf_range(0.5, 0.8), randf_range(0.1, 0.16), 0.05, ParticlePool.Ramp.SNOW, -0.4, 0.4, 1.0,
			spin, centre)
	_storm_mist += dt * STORM_MIST * strength
	while _storm_mist >= 1.0:
		_storm_mist -= 1.0
		var angle := randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var at := centre + out * randf_range(0.5, STORM_RADIUS * 0.85) + Vector3.UP * randf_range(0.2, 1.6)
		smoke.spawn(at, out * 0.5, randf_range(0.7, 1.0), 0.6, 1.5, ParticlePool.Ramp.MIST, -0.2, 1.0, 1.5, 3.0, centre)

## Lightning Dash's shocks: small jagged sparks (Storm Blade's) leaping off his body all over as he dashes.
func _shocks(dt: float) -> void:
	var moving := (wizard.position - _dash_from) / dt if dt > 0.0 else Vector3.ZERO  # (they keep up with him)
	_shock_emit += dt * SHOCK_RATE
	while _shock_emit >= 1.0:
		_shock_emit -= 1.0
		var from := wizard.position + Vector3(randf_range(-0.25, 0.25), randf_range(0.2, 1.7), randf_range(-0.25, 0.25))
		var out := U.random_unit()
		out.y *= 0.5
		_spark(from, from + out.normalized() * randf_range(0.3, 0.6), moving, 0.07, 0.035)  # (brief: it stays by him)

## Phoenix Form's flame aura as he dashes: flames rising all over his body, and a ring of fire on the floor round
## him as far as it sets foes alight (PHOENIX_REACH), so it is plain where the fire reaches.
func _flames(dt: float) -> void:
	_flame_emit += dt * PHOENIX_FLAMES
	while _flame_emit >= 1.0:
		_flame_emit -= 1.0
		var at := wizard.position + Vector3(randf_range(-0.35, 0.35), randf_range(0.1, 1.8), randf_range(-0.35, 0.35))
		fire.spawn(at, Vector3.UP * 1.4, randf_range(0.25, 0.4), 0.4, 0.05, ParticlePool.Ramp.FIRE, 0.0, 0.0, 0.6)
	_ring_emit += dt * PHOENIX_RING_FLAMES
	while _ring_emit >= 1.0:
		_ring_emit -= 1.0
		var angle := randf() * TAU
		var at := wizard.position + Vector3(cos(angle), 0.0, sin(angle)) * PHOENIX_REACH + Vector3.UP * 0.15
		fire.spawn(at, Vector3.UP * randf_range(0.8, 1.6), randf_range(0.2, 0.35), randf_range(0.25, 0.4), 0.05, ParticlePool.Ramp.FIRE,
			0.0, 0.0, 0.35)
	_ring_t -= dt
	if _ring_t <= 0.0:
		_ring_t = 0.06
		ring(wizard.position, PHOENIX_REACH, &"ember")

## Phoenix Form's wings of fire: two wing-shaped cards (shaders/wing_fire) from his shoulders, spread out and swept
## back from the way he faces, laid nearly flat so the camera above sees them whole. They unfold over WING_OPEN s as
## the dash starts and fold away over WING_CLOSE s after it. (Particles alone drew two clouds, not wings: the user's
## call to give them a shape.)
func _tick_wings(dt: float) -> void:
	var on := dash_element == &"fire" and wizard.dodging()
	_wing_open = move_toward(_wing_open, 1.0 if on else 0.0, dt / (WING_OPEN if on else WING_CLOSE))
	if _wing_open <= 0.0:
		if _wings != null: _wings.visible = false
		return
	if _wings == null:
		_wings = Node3D.new()
		_wings.top_level = true
		add_child(_wings)
		_wing_mat = ShaderMaterial.new()
		_wing_mat.shader = preload("res://shaders/wing_fire.gdshader")
		var card := QuadMesh.new()
		card.size = Vector2(PHOENIX_SPAN, PHOENIX_SPAN * 0.85)
		card.center_offset = Vector3(PHOENIX_SPAN * 0.5, -PHOENIX_SPAN * 0.42, 0.0)  # (the shoulder at its corner)
		for k in 2:
			var wing := MeshInstance3D.new()
			wing.mesh = card
			wing.material_override = _wing_mat
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_wings.add_child(wing)
	_wings.visible = true
	_wing_mat.set_shader_parameter(&"open", _wing_open)
	var ahead := Vector3(sin(wizard.yaw), 0.0, cos(wizard.yaw))
	if wizard.dodging():
		var moved := wizard.position - _dash_from
		if Vector2(moved.x, moved.z).length() > 0.001:
			ahead = Vector3(moved.x, 0.0, moved.z).normalized()
	var side := ahead.cross(Vector3.UP)
	_wings.global_position = wizard.position + Vector3.UP * 1.35 - ahead * 0.15
	var spread := lerpf(0.25, 1.0, _wing_open)  # (they unfold outward)
	for k in 2:
		var flip := 1.0 if k == 0 else -1.0
		var wing := _wings.get_child(k) as MeshInstance3D
		var out := (side * flip + Vector3.UP * 0.3 - ahead * 0.35).normalized()
		# (the card's up, toward its leading edge: the screen's up, so the camera sees the wing whole, not edge on)
		var screen_up := wizard.camera.global_transform.basis.y if wizard.camera != null else Vector3.UP
		var forward := (screen_up - out * screen_up.dot(out)).normalized()
		var normal := out.cross(forward)
		wing.transform = Transform3D(Basis(out * spread, forward, normal), side * flip * 0.18)

## Water Form's splashes: drops flung off his body as he dashes, back and up, falling behind him.
func _splash(dt: float) -> void:
	_splash_emit += dt * WATER_FORM_SPLASH
	var moved := wizard.position - _dash_from  # (this frame's step: _dash_from is last frame's place)
	var back := -Vector3(moved.x, 0.0, moved.z).normalized()
	while _splash_emit >= 1.0:
		_splash_emit -= 1.0
		var at := wizard.position + Vector3(randf_range(-0.25, 0.25), randf_range(0.2, 1.6), randf_range(-0.25, 0.25))
		var velocity := back * randf_range(1.0, 2.5) + Vector3.UP * randf_range(1.0, 2.2) + U.random_unit() * 0.6
		mote(at, velocity, randf_range(0.35, 0.55), randf_range(0.03, 0.06), &"splash", false, 9.0)

## What of a blow of `amount` (struck by `from`, if anyone) reaches his health. The life dash is the only one with
## i-frames: while it lasts, nothing hurts him (a green flicker shows the blow missed). Else Seraph Form's barrier
## takes what it can and smites whoever struck it; spent, it breaks in a flash of gold.
## True while Spirit Form makes him untouchable (Life on the dash, mid-dodge): nothing can hurt or grab him (the
## user's call: the only invincible moment in the game, for now).
func spirit() -> bool:
	return dash_element == &"life" and wizard.dodging()


func absorb_damage(amount: float, from: Node3D = null) -> float:
	if spirit():
		burst(wizard.position + Vector3.UP, &"life", 10)
		return 0.0
	var absorbed := minf(amount, _ward)
	_ward -= absorbed
	if absorbed > 0.0:
		_barrier_flash = 1.0
		burst(wizard.position + Vector3.UP, &"holy", 12)
		if from != null and from.has_method(&"smite"):  # (any enemy that can be smitten, not only zombies)
			from.call(&"smite", power(&"holy", &"dash"))
		if _ward <= 0.0:
			_ward_time = 0.0
			burst(wizard.position + Vector3.UP, &"holy", 30)
			ring(wizard.position, SERAPH_RADIUS * 1.4, &"holy")
	return amount - absorbed

## Seraph Form's barrier bubble round him: shown while it holds (fading in and out over 0.08 s), brightening as
## blows land on it.
func _tick_barrier(dt: float) -> void:
	_barrier_flash = maxf(0.0, _barrier_flash - dt * 6.0)
	var holding := _ward > 0.0 and _ward_time > 0.0
	_barrier_strength = move_toward(_barrier_strength, 1.0 if holding else 0.0, dt / 0.08)
	if _barrier_strength <= 0.0:
		if _barrier != null: _barrier.visible = false
		return
	if _barrier == null:
		_barrier = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = SERAPH_RADIUS
		sphere.height = SERAPH_RADIUS * 2.0
		_barrier.mesh = sphere
		_barrier.material_override = ShaderMaterial.new()
		(_barrier.material_override as ShaderMaterial).shader = preload("res://shaders/seraph_barrier.gdshader")
		_barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_barrier.top_level = true
		add_child(_barrier)
	_barrier.visible = true
	_barrier.global_position = wizard.global_position + Vector3.UP * SERAPH_RADIUS * 0.85
	var mat := _barrier.material_override as ShaderMaterial
	mat.set_shader_parameter(&"strength", _barrier_strength)
	mat.set_shader_parameter(&"flash", _barrier_flash)

func _heal(amount: float) -> void:
	if wizard.health > 0.0:
		wizard.health = minf(wizard.max_health, wizard.health + amount)

func tick(dt: float) -> void:
	_maelstrom.tick(dt)
	if special_element != &"lightning" and _rod.away():
		_rod.reset()  # (Lightning Rod taken off: the sword is his again)
	_rod.tick(dt)
	_cooldown = maxf(0.0, _cooldown - dt)
	_ward_time = maxf(0.0, _ward_time - dt)
	_seraph_wait = maxf(0.0, _seraph_wait - dt)
	if _ward_time <= 0.0: _ward = 0.0
	if _cast_delay >= 0.0:
		_cast_delay -= dt
		if _cast_delay < 0.0:
			_cast(_cast_element, _cast_aim)
	_diamond_left = maxf(0.0, _diamond_left - dt)
	if _dash_active and dash_element == &"earth":
		_dash_active = wizard.dodging()  # (Diamond Form: no hits, no trail; the body turns to stone, _tick_stone)
		if not _dash_active:
			_diamond_left = DIAMOND_HOLD
	elif _dash_active:
		for zombie in foes():
			var near := Geometry3D.get_closest_point_to_segment(zombie.position, _dash_from, wizard.position)
			var reach := WINTER_REACH if dash_element == &"cold" else (PHOENIX_REACH if dash_element == &"fire" else 1.6)
			if not _dash_hits.has(zombie.get_instance_id()) and zombie.position.distance_to(near) < reach:
				_dash_hits[zombie.get_instance_id()] = true
				var damage := 35.0 if dash_element == &"fire" else (45.0 if dash_element == &"lightning" else 25.0)
				if dash_element == &"cold":
					damage = WINTER_DAMAGE
					burst(zombie.position + Vector3.UP, &"cold", 20)  # (the gust struck him: plain to see)
					ring(zombie.position, 0.9, &"cold")
				if dash_element == &"water": zombie.soak()  # (Water Form: wet only, no blow)
				elif dash_element == &"fire":  # (Phoenix Form: on fire only, no blow; plain to see)
					zombie.ignite()
					burst(zombie.position + Vector3.UP, &"fire", 20)
					ring(zombie.position, 0.9, &"ember")
					for _i in 14:
						fire.spawn(zombie.position + Vector3.UP * randf_range(0.3, 1.5), U.random_unit() * 1.5 + Vector3.UP * 1.5,
							randf_range(0.3, 0.5), 0.4, 0.05, ParticlePool.Ramp.FIRE, 0.0, 0.0, 0.6)
				elif dash_element != &"life" and dash_element != &"holy":  # (Spirit, Seraph Form: no blow)
					zombie.element_hit(damage * power(dash_element, &"dash"), dash_element, power(dash_element, &"dash"))
		if dash_element == &"water":
			_splash(dt)
		elif dash_element == &"cold":
			_gust(dt)
		elif dash_element == &"fire":
			_flames(dt)
		elif dash_element == &"lightning":
			_shocks(dt)
			beam(_dash_from + Vector3.UP * 0.2, wizard.position + Vector3.UP * 0.2, dash_element)
		elif dash_element != &"life" and dash_element != &"holy":  # (Spirit, Seraph Form: no trail)
			beam(_dash_from + Vector3.UP * 0.2, wizard.position + Vector3.UP * 0.2, dash_element)
		_dash_from = wizard.position
		_dash_active = wizard.dodging()
	_tick_blade_overlay(dt)
	_tick_forms(dt)
	_tick_barrier(dt)
	_tick_storm(dt)
	_tick_wings(dt)
	_tick_gather(dt)
	_tick_waves(dt)
	_tick_bolts(dt)
	if weapon_element == &"life" and wizard._skinned != null and wizard._skinned.sword_out():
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
		item.velocity.y -= item.fall * dt
		item.mesh.position += item.velocity * dt
		var fraction := item.age / item.life
		item.mesh.scale = Vector3.ONE * item.size * (lerpf(0.4, 1.0, fraction) if item.ring else (1.0 - fraction))

## The blade enchantments that live on the sword itself, while it is out: Sharpened Blade's glint (down the blade
## every GLINT_EVERY s); Tidal Blade's water (flowing on it, and drops flung off it while a swing cuts); Hallowed
## Blade's aura (a gold glow and halo); Frost Blade's ice (frost and twinkling crystals on it, cold mist sinking off it); Flame Blade's heat (forge-hot
## metal with crawling cracks, flames rising off it); Storm Blade's charge (jumping veins of lightning, sparks off it).
func _tick_blade_overlay(dt: float) -> void:
	if wizard._skinned == null:
		return
	var out := wizard._skinned.sword_out()
	var overlay: ShaderMaterial = null
	if out and weapon_element == &"earth":
		overlay = _glint_mat
		_glint_t = fmod(_glint_t + dt, GLINT_EVERY)
		var points := wizard._skinned.blade_points()
		_glint_mat.set_shader_parameter(&"base", points[0])
		_glint_mat.set_shader_parameter(&"tip", points[1])
		_glint_mat.set_shader_parameter(&"sweep", lerpf(-0.15, 1.15, minf(1.0, _glint_t / GLINT_RUN)))
	else:
		_glint_t = 0.0
	if out and weapon_element == &"holy":
		overlay = _holy_mat
		var to_blade := wizard._skinned.blade_world().affine_inverse()
		_holy_mat.set_shader_parameter(&"to_blade", to_blade)
		(_holy_mat.next_pass as ShaderMaterial).set_shader_parameter(&"to_blade", to_blade)
	if out and weapon_element == &"fire":
		overlay = _fire_mat
		_fire_mat.set_shader_parameter(&"to_blade", wizard._skinned.blade_world().affine_inverse())
		var blade := wizard._skinned.blade_points()
		_blade_emit += dt * FLAME_RATE
		while _blade_emit >= 1.0:
			_blade_emit -= 1.0
			fire.spawn(blade[0].lerp(blade[1], randf()), Vector3.UP * 0.7, 0.35, 0.16, 0.025, ParticlePool.Ramp.FIRE)
	if out and weapon_element == &"lightning":
		overlay = _storm_mat
		_storm_mat.set_shader_parameter(&"to_blade", wizard._skinned.blade_world().affine_inverse())
		_spark_t -= dt
		if _spark_t <= 0.0:
			_spark_t = randf_range(SPARK_EVERY.x, SPARK_EVERY.y)
			var blade := wizard._skinned.blade_points()
			var from := blade[0].lerp(blade[1], randf_range(0.2, 1.0))
			_spark(from, from + U.random_unit() * randf_range(0.25, 0.5))
	if out and weapon_element == &"cold":
		overlay = _frost_mat
		_frost_mat.set_shader_parameter(&"to_blade", wizard._skinned.blade_world().affine_inverse())
		var blade := wizard._skinned.blade_points()
		_mist_emit += dt * MIST_RATE
		while _mist_emit >= 1.0 and smoke != null:
			_mist_emit -= 1.0
			var at := blade[0].lerp(blade[1], randf())
			var drift := Vector3(randf_range(-0.15, 0.15), -0.25, randf_range(-0.15, 0.15))
			smoke.spawn(at, drift, randf_range(0.7, 1.1), 0.1, 0.42, ParticlePool.Ramp.MIST, -0.4, 1.5)
	if out and weapon_element == &"water":
		overlay = _water_mat
		_water_mat.set_shader_parameter(&"to_blade", wizard._skinned.blade_world().affine_inverse())
		var points := wizard._skinned.blade_points()
		if wizard._skinned.cutting() and _last_blade.size() == 2 and dt > 0.0:
			_blade_emit += dt * SPLASH_RATE
			while _blade_emit >= 1.0:
				_blade_emit -= 1.0
				var k := randf_range(0.35, 1.0)  # (the outer blade, where it moves fastest)
				var at := points[0].lerp(points[1], k)
				var swing := (at - _last_blade[0].lerp(_last_blade[1], k)) / dt
				var velocity := swing * 0.3 + Vector3.UP * 1.2 + U.random_unit() * 0.6
				mote(at, velocity, randf_range(0.3, 0.45), randf_range(0.025, 0.05), &"splash", false, 9.0)
		_last_blade = points
	else:
		_last_blade.clear()
	wizard._skinned.sword_overlay(overlay)

## Storm Blade's spark: a small jagged arc of lightning, gone in a blink.
func _spark(from: Vector3, to: Vector3, velocity := Vector3.ZERO, life := 0.15, size := 0.025) -> void:
	var count := maxi(3, int(from.distance_to(to) / 0.018))
	var kink := Vector3.ZERO
	for i in count:
		var at := from.lerp(to, float(i) / float(count - 1))
		if i % 4 == 0: kink = U.random_unit() * 0.05 if i > 0 and i < count - 1 else Vector3.ZERO
		mote(at + kink, velocity, life, size, &"lightning")

## A small jagged arc of lightning from `from` to `to` (Storm Blade's spark; Lightning Rod's on its blade).
func spark(from: Vector3, to: Vector3) -> void:
	_spark(from, to)

func mote(at: Vector3, velocity: Vector3, life: float, size: float, element: StringName, is_ring := false, fall := 0.0) -> void:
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
	item.fall = fall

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
