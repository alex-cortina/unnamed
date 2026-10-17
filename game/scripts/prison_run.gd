class_name PrisonRun
extends RefCounted
## Run-local rewards and health survive doors, but never leak into a new run.

static var active := false
static var arriving := false
static var rock_unlocked := false
static var health := 100.0
static var max_health := 100.0
const ENEMY_COUNTS: Array[int] = [1, 3, 6, 12, 16, 20, 30]
const SHACKLED_COUNTS: Array[int] = [0, 0, 1, 2, 3, 3, 4]  # (on top of the zombies: the user's call, 2026-10-09)
static var room_number := 1
static var mana := 100.0
static var combat_music_position := 0.0
static var ambient_position := 0.0      # the forest prison's ambient track: where it was, and ...
static var ambient_playing := false     # ... whether it was playing as he left the room (PrisonEncounter)
static var elements: Dictionary[StringName, StringName] = {}
static var ability_ranks: Dictionary[String, int] = {}


static func begin() -> void:
	active = true
	arriving = false
	rock_unlocked = false
	health = 100.0
	max_health = 100.0
	room_number = 1
	mana = Wizard.START_MANA
	combat_music_position = 0.0
	ambient_position = 0.0
	ambient_playing = false
	elements.clear()
	ability_ranks.clear()


static func clear() -> void:
	begin()
	active = false
