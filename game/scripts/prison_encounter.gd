class_name PrisonEncounter
extends Node
signal room_cleared
## One wave per room. Spawn, music, and exit eligibility share the same lifecycle.

const SPAWN_SECONDS := 2.0
const MUSIC_VOLUME := -4.0  # +6 dB: approximately twice the previous playback amplitude.

var player: Wizard
var arena: LowPolyPrison
var world: Node3D
var remaining := 0
var cleared := false
var _elapsed := 0.0
var _music: AudioStreamPlayer
var _label: Label
var _started := false
var _defeated := false
var reward_claimed := false
var _reward_offered := false


func _ready() -> void:
	name = "PrisonEncounter"
	_music = AudioStreamPlayer.new()
	_music.name = "CombatMusic"
	var stream := load("res://assets/audio/prison_combat.ogg") as AudioStreamOggVorbis
	stream.loop = true
	_music.stream = stream
	_music.volume_linear = 0.0
	add_child(_music)
	var layer := CanvasLayer.new()
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = 18.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", load("res://assets/fonts/Figtree.ttf") as Font)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color("d2c1a3"))
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(_label)
	add_child(layer)
	var count := PrisonRun.ENEMY_COUNTS[PrisonRun.room_number - 1]
	var shackled_count := PrisonRun.SHACKLED_COUNTS[PrisonRun.room_number - 1]
	var points := arena.encounter_positions(count + shackled_count)
	for i in shackled_count:  # (the Shackled take the last points; they stand at once, with no rise: the user's call)
		var point := points[points.size() - 1]
		points.resize(points.size() - 1)
		var shackled := Shackled.new()
		shackled.target = player
		shackled.arena = arena
		shackled.position = point
		shackled.rotation.y = atan2(player.position.x - point.x, player.position.z - point.z)
		track(shackled)
		world.add_child(shackled)
	for point in points:
		var zombie := Zombie.new()
		zombie.target = player
		zombie.arena = arena
		zombie.position = point
		zombie.rotation.y = atan2(player.position.x - point.x, player.position.z - point.z)
		track(zombie)
		world.add_child(zombie)
		zombie.begin_spawn(SPAWN_SECONDS)
	_started = true
	_music.play(PrisonRun.combat_music_position)
	_update_label()


## Debug-spawned enemies also keep the room locked until dead. `enemy` is a Zombie or a Shackled (both have `died`).
func track(enemy: Node3D) -> void:
	remaining += 1
	cleared = false
	enemy.connect(&"died", _enemy_died, CONNECT_ONE_SHOT)
	if _started:
		if not _music.playing and not _defeated:
			_elapsed = 0.0
			_music.volume_linear = 0.0
			_music.play(PrisonRun.combat_music_position)
		_update_label()


func _process(delta: float) -> void:
	if player.health <= 0.0:
		_defeated = true
		_stop_music()
		_update_label()
		return
	if cleared or _defeated:
		return
	_elapsed = minf(SPAWN_SECONDS, _elapsed + delta)
	var fade := smoothstep(0.0, SPAWN_SECONDS, _elapsed)
	_music.volume_linear = db_to_linear(MUSIC_VOLUME) * fade


func _enemy_died() -> void:
	remaining = maxi(0, remaining - 1)
	if remaining == 0:
		cleared = true
		_stop_music()
		if not _reward_offered:
			_reward_offered = true
			room_cleared.emit()
	_update_label()


func claim_reward() -> void:
	reward_claimed = true
	_update_label()


## Save before stop resets playback, so the next room resumes the same track.
func _stop_music() -> void:
	if _music.playing:
		PrisonRun.combat_music_position = fposmod(_music.get_playback_position(), _music.stream.get_length())
		_music.stop()


func can_exit() -> bool:
	return _started and cleared and reward_claimed and not _defeated and player.health > 0.0


func _update_label() -> void:
	var prefix := "Room %d / 7" % PrisonRun.room_number
	if _defeated:
		_label.text = prefix + " · Defeated"
	elif cleared:
		_label.text = prefix + (" · Take the crystal — choose an ability" if not reward_claimed else (" · Run complete — top gate returns to title" if PrisonRun.room_number == 7 else " · Room clear — click the top gate"))
	else:
		_label.text = prefix + " · %d %s remaining · Exit locked" % [remaining, "enemy" if remaining == 1 else "enemies"]
