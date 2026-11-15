class_name Player
extends CharacterBody2D
## Platformer hero "Pip". Origin is at the feet.
## Features: acceleration/friction, variable jump height, coyote time, jump buffering,
## enemy stomping, head-bumping blocks, and squash & stretch.

signal died

const W := 22.0
const H := 28.0

@export var run_speed := 260.0
@export var ground_accel := 1900.0
@export var air_accel := 1200.0
@export var friction := 2200.0
@export var jump_velocity := -700.0
@export var gravity_up := 1800.0
@export var gravity_down := 2700.0
@export var max_fall := 900.0
@export var coyote_time := 0.1
@export var jump_buffer := 0.12
@export var stomp_bounce := -480.0

var kill_y := 10000.0
var input_enabled := true
var dead := false

var _coyote := 0.0
var _buffer := 0.0
var _facing := 1.0
var _squash := Vector2.ONE
var _run_t := 0.0
var _was_on_floor := true


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(W, H)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -H / 2.0)
	add_child(col)


func _physics_process(delta: float) -> void:
	if dead:
		velocity.y = min(velocity.y + gravity_down * delta, max_fall)
		position += velocity * delta
		queue_redraw()
		return

	var dir := Input.get_axis("move_left", "move_right") if input_enabled else 0.0
	var on_floor := is_on_floor()

	# Horizontal movement
	if dir != 0.0:
		_facing = sign(dir)
		var accel := ground_accel if on_floor else air_accel
		velocity.x = move_toward(velocity.x, dir * run_speed, accel * delta)
	else:
		var f := friction if on_floor else friction * 0.35
		velocity.x = move_toward(velocity.x, 0.0, f * delta)

	# Jump timers
	_coyote = coyote_time if on_floor else _coyote - delta
	_buffer = jump_buffer if (input_enabled and Input.is_action_just_pressed("jump")) else _buffer - delta

	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_squash = Vector2(0.75, 1.25)

	# Variable jump height: releasing early cuts the jump short.
	if velocity.y < 0.0 and Input.is_action_just_released("jump"):
		velocity.y *= 0.45

	var g := gravity_up if velocity.y < 0.0 else gravity_down
	velocity.y = min(velocity.y + g * delta, max_fall)

	var vy_before := velocity.y
	move_and_slide()

	# Head-bump blocks above us
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var other := c.get_collider()
		if other and other.has_method("bump") and c.get_normal().y > 0.7:
			other.bump()

	# Landing squash
	if is_on_floor() and not _was_on_floor:
		_squash = Vector2(1.3, 0.7)
	_was_on_floor = is_on_floor()

	_check_enemies(vy_before)

	if global_position.y > kill_y:
		die()

	_squash = _squash.lerp(Vector2.ONE, 12.0 * delta)
	_run_t += delta * abs(velocity.x) * 0.06
	queue_redraw()


func _check_enemies(vy_before: float) -> void:
	var me := Rect2(global_position - Vector2(W / 2.0, H), Vector2(W, H))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead or not me.intersects(e.get_hitbox()):
			continue
		var feet_above: bool = global_position.y < e.global_position.y
		if vy_before > 0.0 and feet_above:
			e.squash()
			velocity.y = stomp_bounce * (1.35 if Input.is_action_pressed("jump") else 1.0)
			_squash = Vector2(0.8, 1.2)
		else:
			die()
			return


func die() -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2(0, -650)
	z_index = 10
	get_tree().create_timer(1.4).timeout.connect(func(): died.emit())


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if dead:
		draw_set_transform_matrix(Transform2D(PI, Vector2(0, -H)))  # flipped upside down
	else:
		draw_set_transform(Vector2.ZERO, 0.0, _squash)  # scale from the feet

	var body := Color("ff8a3d")
	var belly := Color("ffe2c2")
	var dark := Color("6b2e0f")
	var f := _facing

	# Legs (animated while running)
	var swing := sin(_run_t) * 4.0 if is_on_floor() and abs(velocity.x) > 10.0 else 0.0
	draw_rect(Rect2(-8 + swing, -6, 6, 6), dark)
	draw_rect(Rect2(2 - swing, -6, 6, 6), dark)

	# Tail
	var tail := PackedVector2Array([Vector2(-f * 9, -12), Vector2(-f * 20, -22 + swing * 0.5), Vector2(-f * 17, -8)])
	Smooth.polygon(self, tail, body)
	draw_circle(Vector2(-f * 19, -21 + swing * 0.5), 3.0, Color.WHITE, true, -1.0, true)

	# Body
	_round_rect(Rect2(-W / 2.0, -H, W, H - 4), 7, body)
	_round_rect(Rect2(-W / 2.0 + 5 + f * 2, -H + 12, W - 10, H - 18), 5, belly)

	# Ears
	Smooth.polygon(self, PackedVector2Array([Vector2(-10, -H + 2), Vector2(-7, -H - 9), Vector2(-2, -H + 1)]), body)
	Smooth.polygon(self, PackedVector2Array([Vector2(2, -H + 1), Vector2(7, -H - 9), Vector2(10, -H + 2)]), body)

	# Scarf
	draw_rect(Rect2(-W / 2.0, -H + 10, W, 4), Color("2bb3a3"))
	draw_rect(Rect2(-f * 9 - 2, -H + 12, 4, 7), Color("2bb3a3"))

	# Eyes
	for ex in [-4.0, 4.0]:
		var p := Vector2(ex + f * 3, -H + 6)
		draw_circle(p, 3.2, Color.WHITE, true, -1.0, true)
		draw_circle(p + Vector2(f * 1.2, 0.3), 1.6, Color("1d1d1d") if not dead else Color.RED, true, -1.0, true)


func _round_rect(r: Rect2, radius: int, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, r)
