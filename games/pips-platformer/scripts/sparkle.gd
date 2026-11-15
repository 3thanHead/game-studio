class_name Sparkle
extends Node2D
## Short-lived burst effect; optionally shows a coin popping upward.

var show_coin := false
var _t := 0.0


static func spawn(parent: Node, at: Vector2, with_coin := false) -> void:
	var s := Sparkle.new()
	s.global_position = at
	s.show_coin = with_coin
	s.z_index = 5
	parent.add_child(s)


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.5:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := _t / 0.5
	var alpha := 1.0 - k
	if show_coin:
		var y := -40.0 * sin(k * PI) - 16.0
		draw_circle(Vector2(0, y), 9, Color(0.85, 0.6, 0, alpha), true, -1.0, true)
		draw_circle(Vector2(0, y), 7, Color(1, 0.82, 0.25, alpha), true, -1.0, true)
	for i in 8:
		var a := TAU * i / 8.0
		var r := 6.0 + 18.0 * k
		draw_circle(Vector2(cos(a), sin(a)) * r, 2.5 * (1.0 - k) + 0.5, Color(1, 0.95, 0.6, alpha), true, -1.0, true)
