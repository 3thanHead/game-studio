class_name Spikes
extends Area2D
## Touching these kills the player.


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 12)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, 10)
	add_child(col)
	body_entered.connect(func(body): if body is Player: body.die())


func _draw() -> void:
	for i in 4:
		var x := -16.0 + i * 8.0
		Smooth.polygon(self, PackedVector2Array([Vector2(x, 16), Vector2(x + 4, 2), Vector2(x + 8, 16)]), Color("c9d1d9"))
		draw_line(Vector2(x + 4, 2), Vector2(x + 8, 16), Color("6e7781"), 1.5)
