class_name CameraRig
extends Node3D
## Third-person camera. Move the mouse to look around; the scroll wheel zooms.
## It also works out what the crosshair (center of the screen) is pointing at.

const SENSITIVITY := 0.0035
const PIVOT_HEIGHT := 1.7
const SHOULDER := Vector3(1.1, 0, 0)

var target: Chicken
var yaw := 0.0
var pitch := -0.3
var camera: Camera3D
var _arm: SpringArm3D


func _ready() -> void:
	top_level = true
	process_physics_priority = 10  # move after the chicken has moved
	_arm = SpringArm3D.new()
	_arm.spring_length = 6.5
	_arm.collision_mask = 1
	_arm.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.position = SHOULDER  # over-the-shoulder, so the chicken never hides the crosshair
	add_child(_arm)
	_arm.add_excluded_object(target.get_rid())
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 600.0
	_arm.add_child(camera)
	global_position = target.global_position + Vector3(0, PIVOT_HEIGHT, 0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		yaw -= event.relative.x * SENSITIVITY
		pitch = clampf(pitch - event.relative.y * SENSITIVITY, -1.3, 0.7)
	elif event is InputEventMouseButton and event.pressed:
		if not captured:
			# Click to grab the mouse again (and don't shoot with this click).
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			target.ignore_click = true
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_arm.spring_length = maxf(3.5, _arm.spring_length - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_arm.spring_length = minf(11.0, _arm.spring_length + 0.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	var goal := target.global_position + Vector3(0, PIVOT_HEIGHT, 0)
	global_position = global_position.lerp(goal, 1.0 - exp(-14.0 * delta))
	rotation = Vector3(pitch, yaw, 0)
	target.cam_yaw = yaw
	_update_aim()


func _update_aim() -> void:
	var from := camera.global_position
	var forward := -camera.global_basis.z
	var to := from + forward * 80.0
	var query := PhysicsRayQueryParameters3D.create(from, to, Plunger.HOOK_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		target.aim_point = hit.position
		target.aim_valid = hit.position.distance_to(target.center()) <= Plunger.RANGE
	else:
		target.aim_point = to
		target.aim_valid = false
