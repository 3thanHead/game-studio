class_name HookRing
extends StaticBody2D
## A floating ring the plunger can stick to. The chicken passes right through it.

var _t := 0.0


func _ready() -> void:
	collision_layer = 4  # only the plunger's ray looks at this layer
	collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = 16
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var glow := 0.5 + 0.5 * sin(_t * 3.0)
	draw_circle(Vector2.ZERO, 24 + glow * 4, Color(1, 0.9, 0.3, 0.18), true, -1.0, true)
	draw_arc(Vector2.ZERO, 14, 0, TAU, 32, Color("5a3d2b"), 8.0, true)
	draw_arc(Vector2.ZERO, 14, 0, TAU, 32, Color("ffcf3a"), 5.0, true)
	draw_arc(Vector2.ZERO, 14, -2.4, -1.4, 8, Color("fff3b0"), 2.0, true)
