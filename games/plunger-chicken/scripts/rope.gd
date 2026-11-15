class_name Rope
extends Node2D
## Draws the rope between the chicken's gun and every plunger that's out.

var chicken: Chicken
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(chicken):
		return
	for p: Plunger in get_tree().get_nodes_in_group("plungers"):
		var a := chicken.gun_tip()
		var b := p.global_position - Vector2.from_angle(p.rotation) * 18.0
		if p.state == Plunger.State.STUCK:
			draw_line(a, b, Color("6b4a2f"), 3.0, true)
			draw_line(a, b, Color("c9a36b"), 1.5, true)
		else:
			# Wiggly rope while it's flying
			var pts := PackedVector2Array()
			var n := 16
			var side := (b - a).orthogonal().normalized()
			for i in n + 1:
				var k := float(i) / n
				pts.append(a.lerp(b, k) + side * sin(k * TAU * 2.0 + _t * 30.0) * 4.0 * sin(k * PI))
			draw_polyline(pts, Color("c9a36b"), 2.0, true)
