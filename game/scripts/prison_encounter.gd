class_name PrisonEncounter
extends Node
signal room_cleared
## One wave per room. Spawn, music, and exit eligibility share the same lifecycle.

const SPAWN_SECONDS := 2.0
const MUSIC_PATH := "res://assets/audio/prison_combat.wav"
const MUSIC_VOLUME := -4.0  # +6 dB: approximately twice the previous playback amplitude.
## The forest prison's ambient track ("The Prison Wakes": ost/the-prison-wakes.wav, its last 1.6 s of silence cut; the
## user's, 2026-10-14) plays in the downtime, never in a fight: it fades in over AMBIENT_IN as a room is cleared (the
## combat music stops, as before), goes on through the next room's door from where it was (PrisonRun.ambient_*), and
## fades out over the next fight's SPAWN_SECONDS as the combat music fades in. As loud as the combat track in its own
## right, it plays AMBIENT_VOLUME, quieter: it supports (the user's taste: quiet supporting sound).
const AMBIENT_PATH := "res://assets/audio/prison_ambient.wav"
const AMBIENT_VOLUME := -12.0
const AMBIENT_IN := 4.5  # (it was 3 s: the user asked for a longer fade in, 2026-10-14)

var player: Wizard
var arena: LowPolyPrison
var world: Node3D
var remaining := 0
var cleared := false
var _elapsed := 0.0
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _ambient_level := 0.0   # 0 to 1: how far faded in
var _ambient_rate := 0.0    # per second: + fading in, - fading out
var _label: Label
var _started := false
var _defeated := false
var reward_claimed := false
var _reward_offered := false


func _ready() -> void:
	name = "PrisonEncounter"
	# (it runs while the game is paused, so the ambient plays and fades on in the crystal's menu: the user's ask,
	# 2026-10-14; measured, the fade had stopped at -23.6 dB, not -12, as the menu opened. All else waits on the pause.)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.name = "CombatMusic"
	# (the master WAV, uncompressed, looping: its import sets both; the Ogg copy sounded compressed, the user said,
	# 2026-10-14: measured, its artifacts only 25 dB under the music)
	_music.stream = load(MUSIC_PATH) as AudioStreamWAV
	_music.volume_linear = 0.0
	_music.process_mode = Node.PROCESS_MODE_PAUSABLE  # (the fight's music pauses with the game; this node does not)
	add_child(_music)
	_ambient = AudioStreamPlayer.new()
	_ambient.name = "AmbientMusic"
	_ambient.stream = load(AMBIENT_PATH) as AudioStreamWAV
	_ambient.volume_linear = 0.0
	add_child(_ambient)
	if PrisonRun.ambient_playing:  # (it was playing through the door: on, then out as this room's fight comes in)
		_ambient_level = 1.0
		_ambient.play(PrisonRun.ambient_position)
		_ambient_rate = -1.0 / SPAWN_SECONDS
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


## Debug-spawned enemies also keep the room locked until dead.
func track(enemy: Enemy) -> void:
	remaining += 1
	cleared = false
	enemy.died.connect(_enemy_died, CONNECT_ONE_SHOT)
	if _started:
		if not _music.playing and not _defeated:
			_ambient_rate = -1.0 / SPAWN_SECONDS  # (a fight again: the ambient goes)
			_elapsed = 0.0
			_music.volume_linear = 0.0
			_music.play(PrisonRun.combat_music_position)
		_update_label()


func _process(delta: float) -> void:
	_tick_ambient(delta)
	if get_tree().paused:
		return
	if player.health <= 0.0:
		_defeated = true
		_stop_music()
		if _ambient.playing:  # (he died: it stops at once, as the fight's: the game over pauses, no fade would end)
			_ambient.stop()
			_ambient_rate = 0.0
			PrisonRun.ambient_playing = false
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
		_start_ambient()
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


## The downtime: the ambient fades in, from where it was.
func _start_ambient() -> void:
	if not _ambient.playing:
		_ambient.play(PrisonRun.ambient_position)
	_ambient_rate = 1.0 / AMBIENT_IN


## The ambient's fade, and its state kept in PrisonRun every frame for the next room (kept as it plays: as the room
## unloads, its player stops before this node could read it).
func _tick_ambient(delta: float) -> void:
	if player.health <= 0.0 and _ambient_rate > 0.0:
		_ambient_rate = -1.0 / SPAWN_SECONDS  # (he died: it goes with the fight's)
	PrisonRun.ambient_playing = _ambient.playing and _ambient_rate >= 0.0
	_save_ambient()
	if _ambient_rate == 0.0:
		return
	_ambient_level = clampf(_ambient_level + _ambient_rate * delta, 0.0, 1.0)
	_ambient.volume_linear = db_to_linear(AMBIENT_VOLUME) * smoothstep(0.0, 1.0, _ambient_level)
	if _ambient_level <= 0.0 and _ambient_rate < 0.0:
		_ambient_rate = 0.0
		_save_ambient()
		_ambient.stop()
		PrisonRun.ambient_playing = false
	elif _ambient_level >= 1.0:
		_ambient_rate = 0.0


func _save_ambient() -> void:
	if _ambient.playing:
		PrisonRun.ambient_position = fposmod(_ambient.get_playback_position(), _ambient.stream.get_length())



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
