class_name OrbitCamera
extends Node3D
## Third-person camera that smoothly follows a target.
## Drag with the left or right mouse button to orbit, scroll to zoom.

@export var target: Node3D
@export var distance: float = 18.0
@export var min_distance: float = 6.0
@export var max_distance: float = 60.0
## Point the camera looks at, measured up from the target's origin.
@export var look_height: float = 2.5
@export var mouse_sensitivity: float = 0.005
@export var follow_sharpness: float = 3.0

var _yaw: float = 0.8
var _pitch: float = -0.3

## Pulls the camera in front of trunks, canopies and rocks so the target stays visible.
@onready var _arm: SpringArm3D = $SpringArm3D


func _ready() -> void:
	var body := target as CollisionObject3D
	if body:
		_arm.add_excluded_object(body.get_rid())
	global_position = _focus_point()
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_yaw -= motion.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, -1.3, -0.03)
		return
	var button := event as InputEventMouseButton
	if button and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(min_distance, distance * 0.9)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(max_distance, distance * 1.1)


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-follow_sharpness * delta)
	global_position = global_position.lerp(_focus_point(), weight)
	_apply()


func _focus_point() -> Vector3:
	return target.global_position + Vector3.UP * look_height


func _apply() -> void:
	rotation = Vector3(_pitch, _yaw, 0.0)
	_arm.spring_length = distance
