class_name Backdrop
extends Node2D
## One repeating strip of parallax scenery.

enum Kind { CLOUDS, FAR_HILLS, NEAR_HILLS }

const WIDTH := 900.0

var kind := Kind.FAR_HILLS
var base_y := 480.0


func _draw() -> void:
	match kind:
		Kind.CLOUDS:
			for c in [Vector2(80, 70), Vector2(380, 40), Vector2(650, 100)]:
				_cloud(c)
		Kind.FAR_HILLS:
			_hills(base_y - 150, 70.0, 3.0, Color("8fd3c7"))
		Kind.NEAR_HILLS:
			_hills(base_y - 95, 45.0, 5.0, Color("5fb98a"))


func _cloud(at: Vector2) -> void:
	var col := Color(1, 1, 1, 0.9)
	draw_circle(at, 22, col, true, -1.0, true)
	draw_circle(at + Vector2(24, 6), 18, col, true, -1.0, true)
	draw_circle(at + Vector2(-24, 8), 16, col, true, -1.0, true)
	draw_rect(Rect2(at + Vector2(-38, 8), Vector2(78, 16)), col)


func _hills(top: float, amp: float, waves: float, col: Color) -> void:
	# Waves must divide WIDTH evenly so the strip tiles seamlessly.
	var pts := PackedVector2Array()
	var n := 60
	for i in n + 1:
		var x := WIDTH * i / n
		pts.append(Vector2(x, top + amp * (0.5 - 0.5 * sin(TAU * waves * x / WIDTH))))
	pts.append(Vector2(WIDTH, base_y + 400))
	pts.append(Vector2(0, base_y + 400))
	Smooth.polygon(self, pts, col)
