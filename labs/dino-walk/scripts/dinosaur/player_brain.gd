class_name PlayerBrain
extends Node
## Lets the player steer a Dinosaur relative to the camera (WASD / arrows / left stick,
## Shift or A-button to hurry). Toggling autopilot hands control to the WanderBrain;
## touching the movement controls takes it back.

signal autopilot_changed(enabled: bool)

@export var body: Dinosaur
@export var wander_brain: WanderBrain
## Movement is relative to this node's facing (normally the camera rig).
@export var view: Node3D
@export var hurry_multiplier: float = 1.8


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_autopilot"):
		_set_autopilot(not wander_brain.enabled)
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if wander_brain.enabled:
		if input == Vector2.ZERO:
			return
		_set_autopilot(false)

	var forward := -view.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := view.global_basis.x
	right.y = 0.0
	right = right.normalized()
	body.desired_direction = right * input.x - forward * input.y
	body.speed_multiplier = hurry_multiplier if Input.is_action_pressed(&"run") else 1.0


func _set_autopilot(on: bool) -> void:
	wander_brain.enabled = on
	body.speed_multiplier = 1.0
	if not on:
		body.desired_direction = Vector3.ZERO
	autopilot_changed.emit(on)
