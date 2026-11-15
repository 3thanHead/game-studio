class_name Nest
extends Area2D
## The goal: a cozy nest with a golden egg. Origin is on the ground.

var _t := 0.0
var _done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(70, 50)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -25)
	add_child(col)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Chicken and not _done:
		_done = true
		get_tree().call_group("game", "win")
		for i in 3:
			Feathers.burst(get_parent(), global_position + Vector2(randf_range(-40, 40), -40), 30, 420.0,
					[Color("e8423b"), Color("ffd23f"), Color("2bb3a3"), Color("8e44d9"), Color("ffffff")])


func _draw() -> void:
	# Golden egg (bobs and sparkles)
	var bob := sin(_t * 2.0) * 2.0
	draw_circle(Vector2(0, -26 + bob), 26 + sin(_t * 4.0) * 3.0, Color(1, 0.85, 0.2, 0.2), true, -1.0, true)
	Smooth.ellipse(self, Vector2(0, -24 + bob), 13, 17, Color("c98a00"))
	Smooth.ellipse(self, Vector2(0, -24 + bob), 11.5, 15.5, Color("ffcf3a"))
	Smooth.ellipse(self, Vector2(-4, -31 + bob), 3, 5, Color("fff3b0"), -0.4)
	# Nest
	Smooth.ellipse(self, Vector2(0, -8), 36, 12, Color("7a4f22"))
	Smooth.ellipse(self, Vector2(0, -10), 32, 9, Color("a5743a"))
	for i in 9:
		var x := -28.0 + i * 7.0
		draw_line(Vector2(x, -14 + (i % 2) * 6), Vector2(x + 10, -4 - (i % 3) * 3), Color("6b4220"), 2.0, true)
