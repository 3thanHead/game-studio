class_name Checkpoint
extends Area2D
## Touch it and this is where you come back after a fall. Origin is on the ground.

var active := false
var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40, 80)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -40)
	add_child(col)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Chicken and not active:
		active = true
		get_tree().call_group("game", "reach_checkpoint", self)
		Feathers.burst(get_parent(), global_position + Vector2(14, -62), 14, 200.0,
				[Color("e8423b"), Color("ffd23f"), Color("2bb3a3"), Color("ffffff")])


func _draw() -> void:
	draw_rect(Rect2(-3, -76, 5, 76), Color("6b4a2f"))
	var col := Color("e8423b") if active else Color("9aa4ab")
	var wave := sin(_t * 6.0) * (2.0 if active else 0.5)
	var pts := PackedVector2Array([
		Vector2(2, -76), Vector2(18, -74 + wave), Vector2(34, -70 + wave * 1.5),
		Vector2(32, -56 + wave * 1.5), Vector2(18, -54 + wave), Vector2(2, -52)])
	Smooth.polygon(self, pts, col)
	Smooth.ellipse(self, Vector2(17, -64 + wave), 4.5, 6, Color("fffaf0") if active else Color("cfd6db"))
