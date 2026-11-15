class_name Chicken
extends CharacterBody3D
## The big round chicken hero, now in 3D, with a plunger gun that works like a grappling hook.
##
## CLICK to shoot the plunger where the crosshair points. HOLD to swing, LET GO to fly.
## RIGHT-CLICK (hold) zips you up the rope. SPACE while swinging jumps off with a boost.

signal fell

const CENTER := Vector3(0, 0.62, 0)  # middle of the body, where the rope pulls

@export var run_speed := 7.0
@export var ground_accel := 55.0
@export var friction := 45.0
@export var air_accel := 26.0
@export var jump_velocity := 10.5
@export var gravity := 26.0
@export var max_fall := 30.0
@export var swing_push := 8.0       # how hard WASD pump the swing
@export var zip_speed := 12.0       # right-click rope pull speed
@export var min_rope := 1.5
@export var swing_jump_boost := 7.0
@export var release_hop := 4.0      # extra upward kick when letting go mid-swing
@export var launch_drag := 12.0     # how fast a big launch slows back to running speed
@export var max_speed := 40.0

var kill_y := -14.0
var input_enabled := true
var plunger: Plunger = null
var rope_len := 0.0
var aim_point := Vector3.ZERO       # set by the camera every frame
var aim_valid := false              # true when the plunger can reach aim_point
var cam_yaw := 0.0                  # camera direction, so W always means "away from camera"
var ignore_click := false           # the click that captures the mouse shouldn't shoot
var model: ChickenModel

var _coyote := 0.0
var _buffer := 0.0
var _ground_jump := false
var _was_on_floor := true
var _rope_corr := Vector3.ZERO
var _shadow: MeshInstance3D
var _shadow_ray: RayCast3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	var shape := CapsuleShape3D.new()
	shape.radius = 0.5
	shape.height = 1.25
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.625, 0)
	add_child(col)

	model = ChickenModel.new()
	add_child(model)

	# A soft round shadow straight below helps judge jumps in 3D.
	_shadow_ray = RayCast3D.new()
	_shadow_ray.target_position = Vector3(0, -40, 0)
	_shadow_ray.collision_mask = 1
	_shadow_ray.position = CENTER
	add_child(_shadow_ray)
	_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.55
	disc.bottom_radius = 0.55
	disc.height = 0.01
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0, 0, 0, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = m
	_shadow.mesh = disc
	_shadow.top_level = true
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


func center() -> Vector3:
	return global_position + CENTER


func gun_tip() -> Vector3:
	return model.gun_tip()


func is_hooked() -> bool:
	return plunger != null and plunger.state == Plunger.State.STUCK


func _physics_process(delta: float) -> void:
	# --- Plunger gun ---
	if input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_action_just_released("shoot"):
			ignore_click = false
			if plunger != null:
				if is_hooked() and not is_on_floor():
					velocity.y += release_hop  # a little "whee!" when letting go
				let_go()
		elif Input.is_action_just_pressed("shoot") and plunger == null and not ignore_click:
			fire_at(aim_point)

	var hooked := is_hooked()
	var on_floor := is_on_floor()

	# Camera-relative movement direction
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if input_enabled else Vector2.ZERO
	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var dir := (cam_basis * Vector3(inp.x, 0, inp.y)).limit_length(1.0)

	# --- Running / steering ---
	var hv := Vector3(velocity.x, 0, velocity.z)
	if on_floor:
		if dir != Vector3.ZERO:
			hv = hv.move_toward(dir * run_speed, ground_accel * delta)
		else:
			hv = hv.move_toward(Vector3.ZERO, friction * delta)
	elif hooked:
		hv += dir * swing_push * delta  # pump the swing
	elif hv.length() > run_speed and hv.dot(dir) >= 0.0:
		# After a big swing launch, ease back toward running speed so you don't overshoot.
		hv = hv.move_toward(hv.normalized() * run_speed, launch_drag * delta) + dir * air_accel * 0.3 * delta
	elif dir != Vector3.ZERO:
		hv = hv.move_toward(dir * run_speed, air_accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	# --- Jumping ---
	var jump_pressed := input_enabled and Input.is_action_just_pressed("jump")
	_coyote = 0.1 if on_floor else _coyote - delta
	_buffer = 0.12 if jump_pressed else _buffer - delta
	if hooked and jump_pressed:
		let_go()
		hooked = false
		velocity.y = maxf(velocity.y, 0.0) + swing_jump_boost
		_buffer = 0.0
		model.squash = Vector3(0.85, 1.2, 0.85)
		_sfx("jump")
	elif _buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_ground_jump = true
		model.squash = Vector3(0.8, 1.25, 0.8)
		Puff.burst(get_parent(), global_position + Vector3(0, 0.1, 0), 4, 2.0)
		_sfx("cluck" if randf() < 0.35 else "jump")
	if _ground_jump and velocity.y > 0.0 and not Input.is_action_pressed("jump"):
		velocity.y *= 0.5  # short hop
		_ground_jump = false

	velocity.y = maxf(velocity.y - gravity * delta, -max_fall)

	# --- Rope ---
	_rope_corr = Vector3.ZERO
	if hooked:
		if input_enabled and Input.is_action_pressed("zip"):
			rope_len = maxf(min_rope, rope_len - zip_speed * delta)
		_apply_rope(delta)

	velocity = velocity.limit_length(max_speed)
	move_and_slide()
	velocity -= _rope_corr  # the correction was only for this step's position

	# --- Landing ---
	if is_on_floor():
		_ground_jump = false
		if not _was_on_floor:
			model.squash = Vector3(1.25, 0.75, 1.25)
			Puff.burst(get_parent(), global_position + Vector3(0, 0.1, 0), 3, 1.5)
	_was_on_floor = is_on_floor()

	if global_position.y < kill_y:
		fell.emit()

	# --- Looks ---
	var face := Vector3.ZERO
	if plunger != null or Input.is_action_pressed("shoot"):
		face = cam_basis * Vector3.FORWARD  # face where we're aiming
	elif hv.length() > 0.5:
		face = hv
	if face != Vector3.ZERO:
		model.target_yaw = atan2(-face.x, -face.z)
	model.animate(delta, is_on_floor(), hv.length(), hooked)
	model.aim_at(plunger.global_position if plunger != null else aim_point)
	model.set_loaded(plunger == null)
	_update_shadow()


## Keep the chicken on the rope: it can swing freely inside the sphere, but not past its edge.
func _apply_rope(delta: float) -> void:
	var anchor := plunger.global_position
	var c := center()
	var off := c + velocity * delta - anchor
	var d := off.length()
	if d <= rope_len or d < 0.001:
		return
	var n := off / d
	var outward := velocity.dot(n)
	if outward > 0.0:
		velocity -= n * outward
	var next2 := c + velocity * delta
	var on_sphere := anchor + (next2 - anchor).normalized() * rope_len
	_rope_corr = (on_sphere - next2) / delta
	velocity += _rope_corr


func fire_at(target: Vector3) -> void:
	plunger = Plunger.new()
	plunger.chicken = self
	get_parent().add_child(plunger)
	var start := gun_tip()
	var dir := (target - start).normalized()
	if dir == Vector3.ZERO:
		dir = Basis(Vector3.UP, cam_yaw) * Vector3.FORWARD
	plunger.launch(start, center(), dir)
	model.squash = Vector3(1.1, 0.92, 1.1)
	_sfx("shoot")


func on_plunger_stuck() -> void:
	rope_len = clampf(center().distance_to(plunger.global_position), min_rope, Plunger.RANGE)
	_sfx("stick")


func let_go() -> void:
	if plunger:
		plunger.retract()
		plunger = null


func respawn(at: Vector3) -> void:
	if plunger:
		plunger.queue_free()
		plunger = null
	global_position = at
	velocity = Vector3.ZERO
	Puff.burst(get_parent(), at + CENTER, 14, 4.0)


func _update_shadow() -> void:
	_shadow_ray.force_raycast_update()
	if _shadow_ray.is_colliding():
		var p := _shadow_ray.get_collision_point()
		var h := center().y - p.y
		_shadow.visible = true
		_shadow.global_position = p + Vector3(0, 0.03, 0)
		var s := clampf(1.0 - h * 0.04, 0.4, 1.0)
		_shadow.scale = Vector3(s, 1, s)
	else:
		_shadow.visible = false


func _sfx(sound: String) -> void:
	get_tree().call_group("game", "sfx", sound)
