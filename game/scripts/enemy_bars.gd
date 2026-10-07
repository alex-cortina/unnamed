class_name EnemyBars
extends Control
## The enemies' health bars: a small one under each enemy (the "enemies" group: a Zombie or a Shackled, his health), shown
## from the first time he is hurt until he dies (the user's call: untouched enemies stay clean, as in Hades). Each is
## the player's bar in little (health_bar.gdshader: the glass tube, the churning red, the lost part lingering, then
## draining after a hit, a flash).

const SHADER := preload("res://shaders/health_bar.gdshader")
const SIZE := Vector2(64.0, 7.0)   # pixels, at 1080 high
const BELOW := 10.0                # pixels under his feet on screen, at 1080 high
const BORDER := 1.5                # pixels of frame (at least)
const TRAIL_WAIT := 0.35           # seconds the lost part lingers ...
const TRAIL_SPEED := 1.2           # ... then drains, of the whole bar per second
const FLASH_TIME := 0.2

## Set by main before _ready.
var camera: Camera3D


class Bar:
	var rect: ColorRect
	var mat: ShaderMaterial
	var trail := 1.0
	var wait := 0.0
	var flash := 0.0
	var last := -1.0


var _bars: Dictionary[int, Bar] = {}   # (by the enemy's instance id)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	if camera == null:
		return
	var k := get_viewport_rect().size.y / 1080.0
	var size_px := (SIZE * k).round()
	var seen: Dictionary[int, bool] = {}
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var health := 0.0
		var max_health := 0.0
		if n is Zombie:
			health = (n as Zombie).health
			max_health = Zombie.MAX_HEALTH
		elif n is Shackled:
			health = (n as Shackled).health
			max_health = Shackled.MAX_HEALTH
		else:
			continue
		var e := n as Node3D
		var id := e.get_instance_id()
		if health >= max_health and not _bars.has(id):
			continue   # (not hurt yet: no bar)
		seen[id] = true
		var b: Bar = _bars.get(id)
		if b == null:
			b = _make_bar()
			b.last = max_health   # (so the first hit's lost part lingers too)
			_bars[id] = b
		var fill := clampf(health / max_health, 0.0, 1.0)
		if b.last >= 0.0 and health < b.last - 0.01:
			b.wait = TRAIL_WAIT
			b.flash = 1.0
		b.last = health
		if fill > b.trail:
			b.trail = fill
		elif b.wait > 0.0:
			b.wait -= dt
		else:
			b.trail = move_toward(b.trail, fill, TRAIL_SPEED * dt)
		b.flash = maxf(0.0, b.flash - dt / FLASH_TIME)
		var at := camera.unproject_position(e.global_position)
		b.rect.size = size_px
		b.rect.position = (at + Vector2(-size_px.x / 2.0, BELOW * k)).round()
		b.rect.visible = not camera.is_position_behind(e.global_position)
		b.mat.set_shader_parameter("size", size_px)
		b.mat.set_shader_parameter("border", maxf(1.0, BORDER * k))
		b.mat.set_shader_parameter("fill", fill)
		b.mat.set_shader_parameter("trail", b.trail)
		b.mat.set_shader_parameter("flash", b.flash * b.flash)
	for id: int in _bars.keys():   # (dead, or gone: his bar goes with him)
		if not seen.has(id):
			_bars[id].rect.queue_free()
			_bars.erase(id)


func _make_bar() -> Bar:
	var b := Bar.new()
	b.mat = ShaderMaterial.new()
	b.mat.shader = SHADER
	b.rect = ColorRect.new()
	b.rect.material = b.mat
	b.rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b.rect)
	return b
