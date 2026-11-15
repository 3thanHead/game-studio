class_name Player
extends CharacterBody3D
## Pip from the 2D demo, rebuilt in 3D. Origin is at the feet.
## Same feel features: acceleration/friction, variable jump height, coyote time,
## jump buffering, enemy stomping, head-bumping blocks, and squash & stretch.
## Movement is relative to the camera.

signal died

const RADIUS := 0.3
const HEIGHT := 0.9

@export var run_speed := 7.0
@export var ground_accel := 50.0
@export var air_accel := 28.0
@export var friction := 60.0
@export var jump_velocity := 13.0
@export var gravity_up := 32.0
@export var gravity_down := 48.0
@export var max_fall := 28.0
@export var coyote_time := 0.1
@export var jump_buffer := 0.12
@export var stomp_bounce := 9.0
@export var turn_speed := 14.0
@export var start_yaw := PI / 2.0  # face +X, down the course

var kill_y := -12.0
var input_enabled := true
var dead := false
var cam_rig: CameraRig

var _coyote := 0.0
var _buffer := 0.0
var _squash := Vector3.ONE
var _run_t := 0.0
var _t := 0.0
var _was_on_floor := true

var _facing: Node3D        # yaw toward movement direction
var _squash_node: Node3D   # scaled from the feet
var _legs: Array[MeshInstance3D] = []
var _pupils: Array[MeshInstance3D] = []
var _tail: Node3D
var _shadow: MeshInstance3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.25
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = HEIGHT / 2.0
	add_child(col)
	_build_model()
	_build_shadow()


func _physics_process(delta: float) -> void:
	_t += delta
	if dead:
		velocity.y = maxf(velocity.y - gravity_down * delta, -max_fall)
		position += velocity * delta
		return

	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back") if input_enabled else Vector2.ZERO
	var yaw := cam_rig.yaw if cam_rig else 0.0
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	var on_floor := is_on_floor()

	# Horizontal movement
	var hv := Vector2(velocity.x, velocity.z)
	if dir.length_squared() > 0.0001:
		var accel := ground_accel if on_floor else air_accel
		hv = hv.move_toward(Vector2(dir.x, dir.z) * run_speed, accel * delta)
		_facing.rotation.y = lerp_angle(_facing.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-turn_speed * delta))
	else:
		var f := friction if on_floor else friction * 0.35
		hv = hv.move_toward(Vector2.ZERO, f * delta)
	velocity.x = hv.x
	velocity.z = hv.y

	# Jump timers
	_coyote = coyote_time if on_floor else _coyote - delta
	_buffer = jump_buffer if (input_enabled and Input.is_action_just_pressed("jump")) else _buffer - delta

	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_squash = Vector3(0.75, 1.25, 0.75)

	# Variable jump height: releasing early cuts the jump short.
	if velocity.y > 0.0 and Input.is_action_just_released("jump"):
		velocity.y *= 0.45

	var g := gravity_up if velocity.y > 0.0 else gravity_down
	velocity.y = maxf(velocity.y - g * delta, -max_fall)

	var vy_before := velocity.y
	move_and_slide()

	# Head-bump blocks above us
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var other := c.get_collider()
		if other and other.has_method("bump") and c.get_normal().y < -0.7:
			other.bump()

	# Landing squash
	if is_on_floor() and not _was_on_floor:
		_squash = Vector3(1.3, 0.7, 1.3)
	_was_on_floor = is_on_floor()

	_check_enemies(vy_before)

	if global_position.y < kill_y:
		die()

	_animate(delta)
	_update_shadow()


func _check_enemies(vy_before: float) -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Slime
		if e == null or e.dead:
			continue
		var d := e.global_position - global_position
		if Vector2(d.x, d.z).length() > RADIUS + Slime.RADIUS * 0.85:
			continue
		var my_top := global_position.y + HEIGHT
		var its_top := e.global_position.y + Slime.HEIGHT
		if global_position.y > its_top or my_top < e.global_position.y:
			continue
		if vy_before < 0.0 and global_position.y > e.global_position.y + Slime.HEIGHT * 0.4:
			e.squash()
			velocity.y = stomp_bounce * (1.35 if Input.is_action_pressed("jump") else 1.0)
			_squash = Vector3(0.8, 1.2, 0.8)
		else:
			die()
			return


func die() -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3(0, 11, 0)
	_shadow.visible = false
	# Flip upside down, like the 2D version.
	_squash_node.scale = Vector3.ONE
	_squash_node.position.y = HEIGHT
	_squash_node.rotation.z = PI
	for p in _pupils:
		p.material_override = Art.mat(Color.RED, 0.3)
	get_tree().create_timer(1.4).timeout.connect(func(): died.emit())


# --- Visuals ----------------------------------------------------------------

func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_run_t += delta * speed * 2.4
	var swing := sin(_run_t) * 0.09 if is_on_floor() and speed > 0.3 else 0.0
	_legs[0].position.z = 0.02 + swing
	_legs[1].position.z = 0.02 - swing
	_tail.rotation.y = sin(_t * 5.0) * 0.25 + swing * 2.0
	_squash = _squash.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
	_squash_node.scale = _squash


func _update_shadow() -> void:
	var from := global_position + Vector3.UP * 0.2
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_shadow.visible = false
		return
	var p: Vector3 = hit.position
	_shadow.visible = true
	_shadow.global_position = p + Vector3.UP * 0.02
	var s := clampf(1.0 - (global_position.y - p.y) * 0.08, 0.35, 1.0)
	_shadow.scale = Vector3(s, 1.0, s)


func _build_shadow() -> void:
	# Blob shadow straight below Pip: the main depth cue for landing jumps in 3D.
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0, 0, 0, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow = Art.part(self, Art.cyl(0.34, 0.34, 0.005), m)
	_shadow.top_level = true
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_model() -> void:
	_facing = Node3D.new()
	_facing.rotation.y = start_yaw
	add_child(_facing)
	_squash_node = Node3D.new()
	_facing.add_child(_squash_node)
	var n := _squash_node

	var body := Art.mat(Color("ff8a3d"), 0.7)
	var belly := Art.mat(Color("ffe2c2"), 0.8)
	var dark := Art.mat(Color("6b2e0f"), 0.8)
	var scarf := Art.mat(Color("2bb3a3"), 0.7)
	var white := Art.mat(Color.WHITE, 0.3)
	var black := Art.mat(Color("1d1d1d"), 0.2)

	# Legs
	for side in [-1.0, 1.0]:
		_legs.append(Art.part(n, Art.box(Vector3(0.13, 0.14, 0.18)), dark, Vector3(side * 0.13, 0.07, 0.02)))

	# Body and belly
	Art.part(n, Art.sphere(0.33, 0.8), body, Vector3(0, 0.45, 0))
	Art.part(n, Art.sphere(0.2, 0.4), belly, Vector3(0, 0.33, 0.16), Vector3.ZERO, Vector3(1, 1, 0.8))

	# Ears, tilted outward
	for side in [-1.0, 1.0]:
		Art.part(n, Art.cyl(0.0, 0.1, 0.24), body, Vector3(side * 0.15, 0.9, 0), Vector3(0, 0, -side * 0.3))

	# Scarf with a tail hanging down the back
	var torus := TorusMesh.new()
	torus.inner_radius = 0.28
	torus.outer_radius = 0.37
	Art.part(n, torus, scarf, Vector3(0, 0.56, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	Art.part(n, Art.box(Vector3(0.1, 0.24, 0.04)), scarf, Vector3(0.1, 0.44, -0.33), Vector3(0.2, 0, 0))

	# Eyes
	for side in [-1.0, 1.0]:
		Art.part(n, Art.sphere(0.075), white, Vector3(side * 0.11, 0.66, 0.255))
		_pupils.append(Art.part(n, Art.sphere(0.04), black, Vector3(side * 0.11, 0.665, 0.315)))

	# Tail: orange cone sweeping up and back, white tip
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.3, -0.27)
	n.add_child(_tail)
	var tail_dir := Vector3(0, 0.6, -0.8)
	Art.part(_tail, Art.cyl(0.05, 0.13, 0.42), body, tail_dir * 0.2, Vector3(-0.93, 0, 0))
	Art.part(_tail, Art.sphere(0.08), white, tail_dir * 0.42)
