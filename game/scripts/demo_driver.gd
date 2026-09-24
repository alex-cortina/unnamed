class_name DemoDriver
extends Node
## Debug only. Created by main.gd when the game is started with the user arg `--demo`
## (e.g. `godot --path game -- --demo`). Feeds a fixed script of input events so the
## game can be recorded with --write-movie. Without --demo this node never exists.

enum Kind { MOUSE, KEY, BUTTON }

## Device id stamped on scripted events, so main.gd can ignore the real mouse while recording.
const DEVICE := 77


class Step:
	var time: float
	var kind: Kind
	var point: Vector2
	var code: int
	var pressed: bool

	func _init(t: float, k: Kind, p: Vector2 = Vector2.ZERO, c: int = 0, down: bool = false) -> void:
		time = t
		kind = k
		point = p
		code = c
		pressed = down


var _steps: Array[Step] = [
	Step.new(0.0, Kind.MOUSE, Vector2(820, 300)),
	Step.new(1.0, Kind.KEY, Vector2.ZERO, KEY_W, true),
	Step.new(1.0, Kind.KEY, Vector2.ZERO, KEY_D, true),
	Step.new(1.8, Kind.KEY, Vector2.ZERO, KEY_W, false),
	Step.new(1.8, Kind.KEY, Vector2.ZERO, KEY_D, false),
	Step.new(2.0, Kind.BUTTON, Vector2.ZERO, MOUSE_BUTTON_LEFT, true),
	Step.new(2.05, Kind.BUTTON, Vector2.ZERO, MOUSE_BUTTON_LEFT, false),
	Step.new(2.8, Kind.MOUSE, Vector2(900, 260)),
	Step.new(2.9, Kind.BUTTON, Vector2.ZERO, MOUSE_BUTTON_RIGHT, true),
	Step.new(3.4, Kind.MOUSE, Vector2(930, 250)),
	Step.new(3.9, Kind.MOUSE, Vector2(960, 240)),
	Step.new(4.4, Kind.BUTTON, Vector2.ZERO, MOUSE_BUTTON_RIGHT, false),
	Step.new(5.8, Kind.KEY, Vector2.ZERO, KEY_A, true),
	Step.new(6.0, Kind.KEY, Vector2.ZERO, KEY_SPACE, true),
	Step.new(6.05, Kind.KEY, Vector2.ZERO, KEY_SPACE, false),
	Step.new(6.4, Kind.KEY, Vector2.ZERO, KEY_A, false),
	Step.new(6.5, Kind.MOUSE, Vector2(640, 420)),
]
var _t := 0.0
var _next := 0
var _mouse := Vector2(640, 360)
var _buttons := 0


func _ready() -> void:
	var main := get_parent() as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true


func _process(delta: float) -> void:
	_t += delta
	while _next < _steps.size() and _steps[_next].time <= _t:
		_run(_steps[_next])
		_next += 1


func _run(s: Step) -> void:
	match s.kind:
		Kind.MOUSE:
			_mouse = s.point
			var m := InputEventMouseMotion.new()
			m.position = _mouse
			m.global_position = _mouse
			m.button_mask = _buttons as MouseButtonMask
			m.device = DEVICE
			Input.parse_input_event(m)
		Kind.KEY:
			var k := InputEventKey.new()
			k.physical_keycode = s.code as Key
			k.keycode = s.code as Key
			k.pressed = s.pressed
			k.device = DEVICE
			Input.parse_input_event(k)
		Kind.BUTTON:
			var b := InputEventMouseButton.new()
			b.button_index = s.code as MouseButton
			b.pressed = s.pressed
			var bit := 1 << (s.code - 1)
			_buttons = (_buttons | bit) if s.pressed else (_buttons & ~bit)
			b.button_mask = _buttons as MouseButtonMask
			b.position = _mouse
			b.global_position = _mouse
			b.device = DEVICE
			Input.parse_input_event(b)
