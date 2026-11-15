extends CharacterBody2D
## Player-controlled cartoon sauropod. A/D or arrows walk, Shift hurries.
## Animation playback speed is tied to the real ground speed, so planted feet never slide,
## including while speeding up or slowing down. Reversing faces the other way immediately.

## Ground speed of the `walk` animation at speed 1, in skeleton units/s (printed by tools/make_anims.mjs).
const WALK_UNITS_PER_SEC := 156.25
## Setup feet sit this many skeleton units above the skeleton origin.
const FEET_LIFT_UNITS := 58.0

@export var rig_scale := 0.34
@export var hurry_factor := 1.7
@export var accel := 220.0          ## px/s² speeding up
@export var decel := 300.0          ## px/s² stopping (a heavy animal doesn't stop dead)

@onready var rig: Node2D = $Rig

var _walk_speed := 0.0             # px/s at animation speed 1
var _facing := -1.0                # -1 = left (as drawn), 1 = right
var _state := ""
## `-- --autopilot` on the command line plays a scripted demo (used for recorded reviews).
var _autopilot := "--autopilot" in OS.get_cmdline_user_args()
var _auto_t := 0.0


## Returns (direction, hurry) for the scripted demo at time t.
func _autopilot_step(t: float) -> Vector2:
	if t < 1.0: return Vector2(0, 0)        # idle
	if t < 5.5: return Vector2(1, 0)        # walk right
	if t < 8.5: return Vector2(1, 1)        # hurry
	if t < 10.5: return Vector2(0, 0)       # slow to a stop, idle
	if t < 14.0: return Vector2(-1, 0)      # walk left
	return Vector2(0, 0)


func _ready() -> void:
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("hurry", [KEY_SHIFT])
	_walk_speed = WALK_UNITS_PER_SEC * rig_scale
	rig.position = Vector2(0, FEET_LIFT_UNITS * rig_scale)
	_apply_facing()
	_set_state("idle")


func _physics_process(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var hurry := Input.is_action_pressed("hurry")
	if _autopilot:
		_auto_t += delta
		var step := _autopilot_step(_auto_t)
		dir = step.x
		hurry = step.y > 0.0

	if dir != 0.0 and signf(dir) != _facing:
		_facing = signf(dir)
		_apply_facing()
		velocity.x = 0.0                      # no backwards drift (it would make the feet slide)

	var target := 0.0
	var rate := decel
	if dir != 0.0:
		target = dir * _walk_speed * (hurry_factor if hurry else 1.0)
		rate = accel if absf(target) > absf(velocity.x) else decel
	velocity.x = move_toward(velocity.x, target, rate * delta)
	if not is_on_floor():
		velocity.y += 1800.0 * delta
	move_and_slide()

	var speed := absf(velocity.x)
	if speed > 4.0:
		_set_state("walk")
		rig.speed = speed / _walk_speed
	else:
		_set_state("idle")
		rig.speed = 1.0


func _apply_facing() -> void:
	rig.scale = Vector2(-_facing * rig_scale, rig_scale)   # drawn facing left


func _add_keys(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _set_state(s: String) -> void:
	if s == _state:
		return
	_state = s
	rig.play(s, true, 0.35 if s == "idle" else 0.25)
