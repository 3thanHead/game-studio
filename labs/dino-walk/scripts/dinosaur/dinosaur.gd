class_name Dinosaur
extends CharacterBody3D
## Moves the dinosaur toward a desired direction (turning gradually, like a big animal)
## and keeps the walk animation playing in step with its ground speed.

## Ground speed at which the walk animation's feet don't slide (m/s).
@export var walk_speed: float = 1.8
## Maximum turn rate (radians per second).
@export var turn_speed: float = 0.9
## How quickly speed changes (m/s²).
@export var acceleration: float = 1.5
@export var walk_animation: StringName = &"Dino_Walk"
@export var animation_player: AnimationPlayer

## Where the dinosaur wants to go, set by a brain node.
## Length is a throttle: 1 or more is full walk speed, less walks slower (analog sticks).
var desired_direction: Vector3 = Vector3.ZERO
## Multiplies walk speed (e.g. hurrying); the animation speeds up to match.
var speed_multiplier: float = 1.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _speed: float = 0.0


func _ready() -> void:
	var walk: Animation = animation_player.get_animation(walk_animation)
	walk.loop_mode = Animation.LOOP_LINEAR
	animation_player.play(walk_animation)
	animation_player.speed_scale = 0.0


func _physics_process(delta: float) -> void:
	var flat := Vector3(desired_direction.x, 0.0, desired_direction.z)
	var target_speed := 0.0
	if flat.length_squared() > 0.0001:
		var throttle := minf(flat.length(), 1.0)
		flat = flat.normalized()
		var forward := -global_basis.z
		var angle := forward.signed_angle_to(flat, Vector3.UP)
		rotate_y(clampf(angle, -turn_speed * delta, turn_speed * delta))
		# Slow down for sharp turns so it swings round instead of pivoting on the spot.
		target_speed = walk_speed * speed_multiplier * throttle * clampf(1.0 - absf(angle) / PI, 0.4, 1.0)

	_speed = move_toward(_speed, target_speed, acceleration * speed_multiplier * delta)
	var forward_now := -global_basis.z
	velocity.x = forward_now.x * _speed
	velocity.z = forward_now.z * _speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()

	# Animate from the speed actually achieved, so the legs stop when blocked by a tree.
	var ground_speed := Vector2(velocity.x, velocity.z).length()
	_speed = minf(_speed, ground_speed + acceleration * delta)
	animation_player.speed_scale = ground_speed / walk_speed
