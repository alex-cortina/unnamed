class_name RoomFlow
extends Node
## The prison run inside one room. main.gd adds it on every stage; it acts only in the prison's rooms (arena set):
## the first cell's Earth crystal (the boulder throw: EarthSpellPickup), the run's fight (PrisonEncounter) and the
## crystal it leaves when the room is cleared (an element's reward, built hidden as the room starts).

## Set by main before it is added.
var world: Node3D
var wizard: Wizard
var caster: Caster
var camera: CameraRig
var abilities: ElementalAbilities
var arena: LowPolyPrison  # null: not a prison room (it does nothing)

var earth_pickup: EarthSpellPickup          # the first cell's crystal, or null
var encounter: PrisonEncounter              # the run's fight in this room, or null
var room_reward: EarthSpellPickup           # the crystal the fight left, once the room is cleared
var prepared_room_reward: EarthSpellPickup  # ... built hidden as the room starts (shown by spawn_reward)


func _ready() -> void:
	name = "RoomFlow"
	if arena == null:
		return
	if not arena.gate_hall and not caster.rock_unlocked:
		var crystal := EarthCrystal.new()
		crystal.position = arena.crystal_spawn()
		world.add_child(crystal)
		earth_pickup = EarthSpellPickup.new()
		earth_pickup.player = wizard
		earth_pickup.caster = caster
		earth_pickup.camera = camera
		earth_pickup.crystal = crystal
		add_child(earth_pickup)


## The run's fight (main calls it once its bars are up, during a run).
func start_encounter() -> void:
	if arena == null or not PrisonRun.active:
		return
	encounter = PrisonEncounter.new()
	encounter.player = wizard
	encounter.arena = arena
	encounter.world = world
	encounter.room_cleared.connect(spawn_reward)
	_prepare_reward()
	add_child(encounter)


## True while a crystal's choice is open (it has the input).
func choosing() -> bool:
	return (room_reward != null and room_reward.state == EarthSpellPickup.State.CHOOSING) \
		or (earth_pickup != null and earth_pickup.state == EarthSpellPickup.State.CHOOSING)


## INTERACT_KEY takes a crystal in reach. True if it used the event.
const INTERACT_KEY := KEY_F  # (the user's call, 2026-10-14; it was E, which is the special's now: Main.SPECIAL_KEY)


func handle_input(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not (key.keycode == INTERACT_KEY or key.physical_keycode == INTERACT_KEY) or not key.pressed or key.echo:
		return false
	if room_reward != null and room_reward.try_interact():
		return true
	return earth_pickup != null and earth_pickup.try_interact()


## Closes any open choice (the player died).
func cancel_choices() -> void:
	if earth_pickup != null and earth_pickup.state == EarthSpellPickup.State.CHOOSING:
		earth_pickup.cancel()
	if room_reward != null and room_reward.state == EarthSpellPickup.State.CHOOSING:
		room_reward.cancel()


## Load the chosen model, upload its resources, and build its menu during room setup.
## The last-enemy callback only reveals these existing nodes.
func _prepare_reward() -> void:
	var element := ElementCatalog.ELEMENTS[randi_range(0, ElementCatalog.ELEMENTS.size() - 1)]
	var crystal := EarthCrystal.new()
	crystal.element = element
	crystal.position = arena.reward_spawn()
	crystal.hide()
	world.add_child(crystal)
	crystal.set_process(false)
	prepared_room_reward = EarthSpellPickup.new()
	prepared_room_reward.element = element
	prepared_room_reward.abilities = abilities
	prepared_room_reward.player = wizard
	prepared_room_reward.caster = caster
	prepared_room_reward.camera = camera
	prepared_room_reward.crystal = crystal
	prepared_room_reward.claimed.connect(encounter.claim_reward)
	prepared_room_reward.hide()
	add_child(prepared_room_reward)
	prepared_room_reward.process_mode = Node.PROCESS_MODE_DISABLED


## The room is cleared: its reward crystal appears, in a burst of its element.
func spawn_reward() -> void:
	if room_reward != null or wizard.health <= 0.0 or prepared_room_reward == null:
		return
	room_reward = prepared_room_reward
	prepared_room_reward = null
	room_reward.crystal.show()
	room_reward.crystal.set_process(true)
	room_reward.show()
	room_reward.process_mode = Node.PROCESS_MODE_ALWAYS
	abilities.burst(room_reward.crystal.position + Vector3(0, 1.2, 0), room_reward.element, 24)
