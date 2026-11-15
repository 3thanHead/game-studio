class_name Chicken
extends CharacterBody2D
## The big round chicken hero, with a plunger gun that works like a grappling hook.
##
## Click to shoot the plunger. When it sticks, HOLD the click to swing on the rope,
## LET GO to fly. W/S (or Up/Down) pull the rope in and out while swinging.

signal fell

const HALF := Vector2(15, 17)  # half the size of the collision box
const GUN_PIVOT := Vector2(0, 3)

@export var run_speed := 250.0
@export var ground_accel := 1800.0
@export var friction := 2000.0
@export var air_accel := 1100.0
@export var jump_velocity := -620.0
@export var gravity := 1700.0
@export var max_fall := 1000.0
@export var swing_push := 900.0     # how hard A/D pump the swing
@export var release_boost := 1.0    # speed multiplier when letting go mid-swing
@export var release_hop := 170.0    # extra upward kick when letting go mid-swing
@export var launch_drag := 380.0    # how fast a swing launch slows back to running speed
@export var reel_speed := 260.0
@export var min_rope := 48.0
@export var swing_jump_boost := 380.0
@export var max_speed := 1500.0

var kill_y := 100000.0
var input_enabled := true
var plunger: Plunger = null
var rope_len := 0.0
var aim := Vector2.RIGHT
var facing := 1.0
var camera: Camera2D

var _coyote := 0.0
var _buffer := 0.0
var _ground_jump := false
var _squash := Vector2.ONE
var _run_t := 0.0
var _was_on_floor := true
var _rope_corr := Vector2.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0
	var shape := RectangleShape2D.new()
	shape.size = HALF * 2.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	add_child(camera)


func is_hooked() -> bool:
	return plunger != null and plunger.state == Plunger.State.STUCK


func gun_tip() -> Vector2:
	return global_position + GUN_PIVOT + aim * 30.0


func _physics_process(delta: float) -> void:
	var to_mouse := get_global_mouse_position() - (global_position + GUN_PIVOT)
	if to_mouse.length() > 4.0:
		aim = to_mouse.normalized()
	if absf(aim.x) > 0.05:
		facing = signf(aim.x)

	# --- Plunger gun ---
	if input_enabled:
		if Input.is_action_just_pressed("shoot") and plunger == null:
			_fire()
		elif Input.is_action_just_released("shoot") and plunger != null:
			if is_hooked() and not is_on_floor():
				# Letting go mid-swing gives a little extra "whee!" so launches feel strong.
				velocity *= release_boost
				velocity.y -= release_hop
			let_go()

	var hooked := is_hooked()
	var dir := Input.get_axis("move_left", "move_right") if input_enabled else 0.0
	var on_floor := is_on_floor()

	# --- Running ---
	if on_floor:
		if dir != 0.0:
			velocity.x = move_toward(velocity.x, dir * run_speed, ground_accel * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, friction * delta)
	elif hooked:
		velocity.x += dir * swing_push * delta  # pump the swing
	elif absf(velocity.x) > run_speed and signf(velocity.x) != -dir:
		# After a big swing launch, ease back toward running speed so you don't overshoot.
		velocity.x = move_toward(velocity.x, signf(velocity.x) * run_speed, launch_drag * delta)
	elif dir != 0.0:
		velocity.x = move_toward(velocity.x, dir * run_speed, air_accel * delta)

	# --- Jumping ---
	var jump_pressed := input_enabled and (Input.is_action_just_pressed("jump") \
			or (not hooked and Input.is_action_just_pressed("up")))
	_coyote = 0.1 if on_floor else _coyote - delta
	_buffer = 0.12 if jump_pressed else _buffer - delta

	if hooked and jump_pressed:
		# Jump off the rope with a little boost.
		let_go()
		hooked = false
		velocity.y = minf(velocity.y, 0.0) - swing_jump_boost
		_buffer = 0.0
		_squash = Vector2(0.8, 1.2)
		_sfx("jump")
	elif _buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_ground_jump = true
		_squash = Vector2(0.75, 1.25)
		Feathers.burst(get_parent(), global_position + Vector2(0, HALF.y), 3)
		_sfx("cluck" if randf() < 0.35 else "jump")

	# Short hop if the jump button is released early.
	if _ground_jump and velocity.y < 0.0 \
			and not (Input.is_action_pressed("jump") or Input.is_action_pressed("up")):
		velocity.y *= 0.5
		_ground_jump = false

	velocity.y = minf(velocity.y + gravity * delta, max_fall)

	# --- Rope ---
	_rope_corr = Vector2.ZERO
	if hooked:
		var reel := Input.get_axis("up", "down") if input_enabled else 0.0
		rope_len = clampf(rope_len + reel * reel_speed * delta, min_rope, Plunger.RANGE)
		_apply_rope(delta)

	velocity = velocity.limit_length(max_speed)
	move_and_slide()
	velocity -= _rope_corr  # the correction was only for this step's position

	# --- Landing ---
	if is_on_floor():
		_ground_jump = false
		if not _was_on_floor:
			_squash = Vector2(1.3, 0.7)
			Feathers.burst(get_parent(), global_position + Vector2(0, HALF.y), 2)
	_was_on_floor = is_on_floor()

	if global_position.y > kill_y:
		fell.emit()

	_squash = _squash.lerp(Vector2.ONE, 10.0 * delta)
	if is_on_floor():
		_run_t += delta * absf(velocity.x) * 0.06
	queue_redraw()


func _process(delta: float) -> void:
	# Let the camera peek toward where you're aiming.
	camera.offset = camera.offset.lerp(aim * 90.0, 3.0 * delta)


## Keep the chicken on the rope: it can swing freely inside the circle, but not go past its edge.
func _apply_rope(delta: float) -> void:
	var anchor := plunger.global_position
	var next := global_position + velocity * delta
	var off := next - anchor
	var d := off.length()
	if d <= rope_len or d < 0.001:
		return
	var n := off / d
	var outward := velocity.dot(n)
	if outward > 0.0:
		velocity -= n * outward
	var next2 := global_position + velocity * delta
	var on_circle := anchor + (next2 - anchor).normalized() * rope_len
	_rope_corr = (on_circle - next2) / delta
	velocity += _rope_corr


func _fire() -> void:
	plunger = Plunger.new()
	plunger.chicken = self
	plunger.global_position = gun_tip()
	plunger.ray_start = global_position  # start the hit check inside the chicken, so close walls count
	plunger.vel = aim * Plunger.SPEED
	get_parent().add_child(plunger)
	_squash = Vector2(1.12, 0.9)
	_sfx("shoot")


func on_plunger_stuck() -> void:
	rope_len = clampf(global_position.distance_to(plunger.global_position), min_rope, Plunger.RANGE)
	_sfx("stick")


func let_go() -> void:
	if plunger:
		plunger.retract()
		plunger = null


func respawn(at: Vector2) -> void:
	if plunger:
		plunger.queue_free()
		plunger = null
	global_position = at
	velocity = Vector2.ZERO
	camera.reset_smoothing()
	Feathers.burst(get_parent(), at, 10, 220.0)


func _sfx(sound: String) -> void:
	get_tree().call_group("game", "sfx", sound)


# --- Drawing ------------------------------------------------------------------

const WHITE := Color("fffaf0")
const CREAM := Color("f3e3c3")
const RED := Color("e8423b")
const ORANGE := Color("ffa62b")
const OUTLINE := Color("5a3d2b")
const CHUNK := 1.25  # how big the chicken is drawn (bigger = thicker chicken)


func _draw() -> void:
	var f := facing
	var feet := Vector2(0, HALF.y)
	# Squash & stretch from the feet. CHUNK makes him extra thick!
	draw_set_transform(feet, 0.0, _squash * CHUNK)
	var o := -feet  # draw relative to the body center

	# Legs
	if is_on_floor():
		var swing := sin(_run_t) * 6.0 if absf(velocity.x) > 10.0 else 0.0
		_leg(o + Vector2(-6, 10), o + Vector2(-6 + swing, 18))
		_leg(o + Vector2(6, 10), o + Vector2(6 - swing, 18))
	else:
		var dangle := 3.0 if is_hooked() else 0.0
		_leg(o + Vector2(-6, 10), o + Vector2(-8 - dangle, 17))
		_leg(o + Vector2(6, 10), o + Vector2(4 - dangle, 17))

	# Tail feathers
	for i in 3:
		var a := -0.7 + i * 0.5
		var p := o + Vector2(-f * 17, -6) + Vector2(-f * cos(a), sin(a)) * 7.0
		Smooth.ellipse(self, p, 8, 4, WHITE, a * -f + (PI if f < 0 else 0.0))
	# Thick round body
	Smooth.ellipse(self, o + Vector2(0, 1), 21, 19, OUTLINE)
	Smooth.ellipse(self, o + Vector2(0, 1), 19.5, 17.5, WHITE)
	Smooth.ellipse(self, o + Vector2(f * 3, 8), 12, 8, CREAM)
	# Comb
	for i in 3:
		Smooth.ellipse(self, o + Vector2(f * (2 + i * 4.5), -17 - (1 if i == 1 else 0)), 4.5, 5, RED)
	# Eye
	var eye := o + Vector2(f * 9, -6)
	Smooth.ellipse(self, eye, 5, 5.5, Color.WHITE)
	Smooth.ellipse(self, eye + aim * 1.8, 2.6, 2.8, Color("1d1d1d"))
	Smooth.ellipse(self, eye + aim * 1.8 + Vector2(-0.8, -1), 0.9, 0.9, Color.WHITE)
	# Beak and wattle
	Smooth.polygon(self, PackedVector2Array([o + Vector2(f * 16, -4), o + Vector2(f * 26, 0), o + Vector2(f * 16, 3)]), ORANGE)
	Smooth.ellipse(self, o + Vector2(f * 16, 7), 3, 4, RED)

	# Plunger gun (not squashed, always points at the mouse)
	draw_set_transform(GUN_PIVOT, aim.angle(), Vector2(1, signf(aim.x) if aim.x != 0.0 else 1.0))
	draw_rect(Rect2(2, -6, 22, 12), Color("2bb3a3"))
	draw_rect(Rect2(2, -6, 22, 4), Color("5fd6c8"))
	draw_rect(Rect2(6, 4, 6, 9), Color("1f8075"))
	draw_rect(Rect2(22, -7, 4, 14), Color("1f5a54"))
	if plunger == null:
		# Loaded plunger peeking out of the barrel
		draw_rect(Rect2(26, -1.5, 6, 3), Color("b07a3c"))
		Smooth.polygon(self, _cup_points(Vector2(33, 0), 7.0), RED)
	# Wing holding the gun
	Smooth.ellipse(self, Vector2(6, 3), 7, 6, OUTLINE)
	Smooth.ellipse(self, Vector2(6, 3), 6, 5, WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _leg(from: Vector2, to: Vector2) -> void:
	draw_line(from, to, ORANGE, 3.0, true)
	draw_line(to, to + Vector2(facing * 5, 0), ORANGE, 3.0, true)


static func _cup_points(at: Vector2, r: float) -> PackedVector2Array:
	# A half-circle rubber cup opening toward +x.
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI / 2.0 + PI * i / 12.0
		pts.append(at + Vector2(-cos(a) * r * 0.6, sin(a) * r))
	return pts
