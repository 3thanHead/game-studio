class_name Goal
extends Area2D
## End-of-level flag. Origin is at the base of the pole.

const POLE_H := 160.0

var _t := 0.0
var _raised := 0.0
var _reached := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20, POLE_H)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -POLE_H / 2.0)
	add_child(col)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if _reached or not (body is Player) or body.dead:
		return
	_reached = true
	Sparkle.spawn(get_parent(), global_position + Vector2(0, -POLE_H))
	create_tween().tween_property(self, "_raised", 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().call_group("game", "level_complete")


func _draw() -> void:
	draw_rect(Rect2(-10, -8, 20, 8), Color("5b6770"))
	draw_rect(Rect2(-2, -POLE_H, 4, POLE_H - 8), Color("e8eef2"))
	draw_circle(Vector2(0, -POLE_H), 5, Color("ffd23f"), true, -1.0, true)
	# Waving pennant: starts low on the pole, rises to the top when reached.
	var base_y: float = lerp(-40.0, -POLE_H + 6.0, _raised)
	var pts := PackedVector2Array()
	var steps := 8
	for i in steps + 1:
		var x := 2.0 + i * 5.0
		pts.append(Vector2(x, base_y + sin(_t * 6.0 - i * 0.6) * 2.0 * i / steps))
	for i in range(steps, -1, -1):
		var x := 2.0 + i * 5.0
		var h := 26.0 * (1.0 - float(i) / (steps + 4))
		pts.append(Vector2(x, base_y + h + sin(_t * 6.0 - i * 0.6) * 2.0 * i / steps))
	Smooth.polygon(self, pts, Color("2bb3a3"))
	draw_circle(Vector2(14, base_y + 11), 4, Color("fff6d5"), true, -1.0, true)
