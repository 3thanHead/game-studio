class_name Slime
extends CharacterBody2D
## Patrolling enemy. Turns around at walls and ledges. Stomp it from above.

const SIZE := 24.0

@export var speed := 60.0

var kill_y := 10000.0
var dead := false

var _dir := -1.0
var _t := 0.0
var _ray: RayCast2D


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(SIZE, SIZE)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	_ray = RayCast2D.new()
	_ray.collision_mask = 1
	add_child(_ray)
	_t = randf() * TAU


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	velocity.y = min(velocity.y + 1800.0 * delta, 900.0)
	velocity.x = _dir * speed
	_ray.target_position = Vector2(_dir * SIZE * 0.5, SIZE)
	move_and_slide()
	if is_on_wall() or (is_on_floor() and not _ray.is_colliding()):
		_dir = -_dir
	if global_position.y > kill_y:
		queue_free()
	queue_redraw()


func get_hitbox() -> Rect2:
	return Rect2(global_position - Vector2(SIZE, SIZE) * 0.45, Vector2(SIZE, SIZE) * 0.9)


func squash() -> void:
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	queue_redraw()
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


func _draw() -> void:
	var col := Color("8e44d9")
	var hi := Color("c792ff")
	var half := SIZE / 2.0
	if dead:
		# Flattened puddle
		draw_rect(Rect2(-half - 2, half - 6, SIZE + 4, 6), col)
		draw_line(Vector2(-5, half - 3), Vector2(-2, half - 3), Color.BLACK, 2)
		draw_line(Vector2(2, half - 3), Vector2(5, half - 3), Color.BLACK, 2)
		return
	var wobble := sin(_t * 10.0) * 1.5
	var top := -half + 2 + wobble
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		pts.append(Vector2(cos(a) * (half + 1), top + half + sin(a) * (half - wobble * 0.5)))
	pts.append(Vector2(half + 1, half))
	pts.append(Vector2(-half - 1, half))
	Smooth.polygon(self, pts, col)
	draw_circle(Vector2(-5, top + 5), 3, hi, true, -1.0, true)
	for ex in [-4.0, 4.0]:
		var p := Vector2(ex + _dir * 2, top + 10)
		draw_circle(p, 3.0, Color.WHITE, true, -1.0, true)
		draw_circle(p + Vector2(_dir * 1.2, 0.5), 1.5, Color.BLACK, true, -1.0, true)
