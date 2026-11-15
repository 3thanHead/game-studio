class_name Backdrop
extends Node2D
## One repeating strip of farm scenery for the parallax background.

enum Kind { CLOUDS, FAR_HILLS, NEAR_HILLS }

const WIDTH := 1200.0

var kind := Kind.FAR_HILLS
var base_y := 700.0


func _draw() -> void:
	match kind:
		Kind.CLOUDS:
			for c in [Vector2(100, 80), Vector2(480, 40), Vector2(820, 120), Vector2(1080, 60)]:
				_cloud(c)
		Kind.FAR_HILLS:
			_hills(base_y - 260, 80.0, 3.0, Color("9fd8c6"))
		Kind.NEAR_HILLS:
			_hills(base_y - 170, 50.0, 4.0, Color("6cc08b"))
			_barn(Vector2(300, base_y - 175))
			_tree(Vector2(760, base_y - 160))
			_tree(Vector2(1010, base_y - 200))


func _cloud(at: Vector2) -> void:
	var col := Color(1, 1, 1, 0.9)
	draw_circle(at, 26, col, true, -1.0, true)
	draw_circle(at + Vector2(28, 8), 20, col, true, -1.0, true)
	draw_circle(at + Vector2(-28, 10), 18, col, true, -1.0, true)
	draw_rect(Rect2(at + Vector2(-44, 10), Vector2(90, 18)), col)


func _hills(top: float, amp: float, waves: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := 80
	for i in n + 1:
		var x := WIDTH * i / n
		pts.append(Vector2(x, top + amp * (0.5 - 0.5 * sin(TAU * waves * x / WIDTH))))
	pts.append(Vector2(WIDTH, base_y + 600))
	pts.append(Vector2(0, base_y + 600))
	Smooth.polygon(self, pts, col)


func _barn(at: Vector2) -> void:
	var c := Color("d0574a")
	draw_rect(Rect2(at + Vector2(-40, -50), Vector2(80, 50)), c)
	Smooth.polygon(self, PackedVector2Array([at + Vector2(-46, -48), at + Vector2(0, -80), at + Vector2(46, -48)]), Color("a8443a"))
	draw_rect(Rect2(at + Vector2(-14, -34), Vector2(28, 34)), Color("f5e6d0"))
	draw_line(at + Vector2(-14, -34), at + Vector2(14, 0), Color("d0574a"), 3.0, true)
	draw_line(at + Vector2(14, -34), at + Vector2(-14, 0), Color("d0574a"), 3.0, true)


func _tree(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-5, -30), Vector2(10, 30)), Color("8a5a2b"))
	draw_circle(at + Vector2(0, -44), 24, Color("4fa86a"), true, -1.0, true)
	draw_circle(at + Vector2(-14, -34), 16, Color("4fa86a"), true, -1.0, true)
	draw_circle(at + Vector2(14, -34), 16, Color("4fa86a"), true, -1.0, true)
