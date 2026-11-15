class_name BonusBlock
extends StaticBody2D
## Solid block that releases a coin when hit from below.

const SIZE := 32.0

var used := false
var _offset := 0.0
var _t := 0.0


func _ready() -> void:
	collision_layer = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(SIZE, SIZE)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func bump() -> void:
	if used:
		return
	used = true
	get_tree().call_group("game", "add_coin")
	Sparkle.spawn(get_parent(), global_position, true)
	var tw := create_tween()
	tw.tween_property(self, "_offset", -8.0, 0.07)
	tw.tween_property(self, "_offset", 0.0, 0.1)


func _draw() -> void:
	var r := Rect2(-SIZE / 2.0, -SIZE / 2.0 + _offset, SIZE, SIZE)
	if used:
		draw_rect(r, Color("8a6a4a"))
		draw_rect(r.grow(-3), Color("a5835f"))
		return
	var pulse := 0.85 + 0.15 * sin(_t * 4.0)
	draw_rect(r, Color("b8640b"))
	draw_rect(r.grow(-3), Color("f7a823") * Color(pulse, pulse, pulse))
	for c in [Vector2(-11, -11), Vector2(11, -11), Vector2(-11, 11), Vector2(11, 11)]:
		draw_circle(c + Vector2(0, _offset), 2, Color("b8640b"), true, -1.0, true)
	# Star emblem
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + PI * i / 5.0
		var rad := 9.0 if i % 2 == 0 else 4.0
		pts.append(Vector2(cos(a), sin(a)) * rad + Vector2(0, _offset + 1))
	Smooth.polygon(self, pts, Color("fff6d5"))
