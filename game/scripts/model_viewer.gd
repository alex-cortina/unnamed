class_name ModelViewer
extends Node
## Debug only. Created by main.gd when the game is started with the user arg
## `--model-view` (e.g. `godot --path game -- --model-view`). A close camera circles the
## player slowly in the lit room: one turn standing idle, then one turn holding a charge,
## so the model can be judged up close (and recorded with --write-movie).
## Without --model-view this node never exists.

const DIST := 2.7
const EYE_Y := 1.5
const LOOK_Y := 0.95
const FOV := 40.0
const TURN_TIME := 9.0  # seconds per full circle
const CHARGE_AT := 9.0
const SPOT := Vector3(-4.5, 0.0, -5.5)  # near a wall torch, so his back is lit too

var _camera: Camera3D
var _wizard: Wizard
var _caster: Caster
var _t := 0.0


func _init(camera: Camera3D, wizard: Wizard, caster: Caster) -> void:
	_camera = camera
	_wizard = wizard
	_caster = caster
	_wizard.position = SPOT


## Called by main after the game camera has updated: moves the camera to the orbit and
## returns the aim point to use (he keeps facing +Z).
func tick(dt: float) -> Vector3:
	var was := _t
	_t += dt
	if was < CHARGE_AT and _t >= CHARGE_AT:
		_caster.start_charge()
	var center := _wizard.position
	var angle := _t / TURN_TIME * TAU  # starts in front of him (he faces +Z)
	var eye := center + Vector3(sin(angle) * DIST, EYE_Y, cos(angle) * DIST)
	_camera.fov = FOV
	_camera.look_at_from_position(eye, center + Vector3(0, LOOK_Y, 0), Vector3.UP)
	return center + Vector3(0, 0, 5)
