class_name Crosshair
extends Node2D
## Aiming cursor. A green target shows exactly where the plunger will stick;
## the cursor turns gray when there's nothing in range to stick to.

var chicken: Chicken
var _hit_point = null  # Vector2 or null
var _t := 0.0


func _ready() -> void:
	z_index = 100
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _physics_process(_delta: float) -> void:
	_hit_point = null
	if not is_instance_valid(chicken) or chicken.plunger != null:
		return
	var from := chicken.global_position
	var to := from + chicken.aim * Plunger.RANGE
	var query := PhysicsRayQueryParameters2D.create(from, to, Plunger.HOOK_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		_hit_point = hit.position


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var m := get_global_mouse_position()
	var can_stick: bool = _hit_point != null
	var col := Color("7dff7a") if can_stick else Color("d0d6da")
	if can_stick:
		var hp: Vector2 = _hit_point
		var r := 9.0 + sin(_t * 8.0) * 2.0
		draw_arc(hp, r, 0, TAU, 24, Color(0, 0, 0, 0.5), 5.0, true)
		draw_arc(hp, r, 0, TAU, 24, col, 3.0, true)
	draw_arc(m, 12, 0, TAU, 24, Color(0, 0, 0, 0.6), 5.0, true)
	draw_arc(m, 12, 0, TAU, 24, col, 2.5, true)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(m + d * 6, m + d * 17, Color(0, 0, 0, 0.6), 4.0, true)
		draw_line(m + d * 6, m + d * 17, col, 2.0, true)
