class_name CameraRig
extends Node3D
## Third-person orbit camera. Mouse (when captured), right stick, or Q/E to orbit.
## A SpringArm3D pulls the camera in when level geometry gets between it and Pip.

const LOOK_OFFSET := Vector3(0, 1.0, 0)

@export var distance := 6.5
@export var mouse_sensitivity := 0.003
@export var stick_speed := 3.0

var target: Player
var yaw := -PI / 2.0   # looking down +X, along the course
var pitch := -0.35
var camera: Camera3D

var _pivot: Node3D


func _ready() -> void:
	top_level = true
	_pivot = Node3D.new()
	add_child(_pivot)
	var arm := SpringArm3D.new()
	arm.spring_length = distance
	arm.collision_mask = 1
	arm.margin = 0.2
	var probe := SphereShape3D.new()
	probe.radius = 0.2
	arm.shape = probe
	_pivot.add_child(arm)
	camera = Camera3D.new()
	camera.fov = 65.0
	camera.current = true
	arm.add_child(camera)
	if target:
		global_position = target.global_position + LOOK_OFFSET
	_apply_rotation()


func _unhandled_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= mm.relative.x * mouse_sensitivity
		pitch = clampf(pitch - mm.relative.y * mouse_sensitivity, -1.25, 0.35)


func _physics_process(delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() < 0.2:
		stick = Vector2.ZERO
	stick.x += Input.get_axis("cam_left", "cam_right")
	yaw -= stick.x * stick_speed * delta
	pitch = clampf(pitch - stick.y * stick_speed * delta, -1.25, 0.35)
	_apply_rotation()

	if target and not target.dead:
		var goal := target.global_position + LOOK_OFFSET
		global_position = global_position.lerp(goal, 1.0 - exp(-12.0 * delta))


func _apply_rotation() -> void:
	rotation = Vector3(0, yaw, 0)
	_pivot.rotation.x = pitch
