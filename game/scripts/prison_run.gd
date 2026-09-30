class_name PrisonRun
extends RefCounted
## Run-local rewards and health survive doors, but never leak into a new run.

static var active := false
static var arriving := false
static var rock_unlocked := false
static var health := 100.0
static var max_health := 100.0


static func begin() -> void:
	active = true
	arriving = false
	rock_unlocked = false
	health = 100.0
	max_health = 100.0


static func clear() -> void:
	begin()
	active = false
