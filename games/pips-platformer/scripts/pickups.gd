class_name Coin
extends Area2D
## Spinning collectible.

var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = 10
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	_t = position.x * 0.02
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Player and not body.dead:
		get_tree().call_group("game", "add_coin")
		Sparkle.spawn(get_parent(), global_position)
		queue_free()


func _draw() -> void:
	var w: float = max(abs(cos(_t * 3.0)), 0.15)
	draw_set_transform(Vector2(0, sin(_t * 2.0) * 2.0), 0.0, Vector2(w, 1))
	draw_circle(Vector2.ZERO, 9, Color("d99a00"), true, -1.0, true)
	draw_circle(Vector2.ZERO, 7, Color("ffd23f"), true, -1.0, true)
	draw_rect(Rect2(-1.5, -4, 3, 8), Color("fff3b0"))
