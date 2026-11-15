class_name Corn
extends Area2D
## A tasty corn cob to collect.

var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = 14
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	_t = position.x * 0.03
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Chicken:
		get_tree().call_group("game", "collect_corn")
		Feathers.burst(get_parent(), global_position, 8, 160.0, [Color("ffd23f"), Color("fff3b0"), Color("7cc44f")])
		queue_free()


func _draw() -> void:
	var y := sin(_t * 2.5) * 3.0
	var tilt := sin(_t * 1.7) * 0.15
	draw_set_transform(Vector2(0, y), tilt, Vector2.ONE)
	# Husk leaves
	Smooth.polygon(self, PackedVector2Array([Vector2(-2, 10), Vector2(-10, -2), Vector2(-5, 13)]), Color("5aa83a"))
	Smooth.polygon(self, PackedVector2Array([Vector2(2, 10), Vector2(10, -2), Vector2(5, 13)]), Color("7cc44f"))
	# Cob
	Smooth.ellipse(self, Vector2(0, -1), 6.5, 11.5, Color("d99a00"))
	Smooth.ellipse(self, Vector2(0, -1), 5.5, 10.5, Color("ffd23f"))
	for row in 5:
		for c in 2:
			Smooth.ellipse(self, Vector2(-2.2 + c * 4.4, -8 + row * 3.6), 1.4, 1.2, Color("fff3b0"))
