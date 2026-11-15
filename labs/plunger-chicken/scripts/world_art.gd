class_name WorldArt
extends Node2D
## Draws the floating grassy platforms ("=") and dirt ground blocks ("#").

var tile := 32
var runs: Array = []    # [x, y, width, char] for each horizontal run of tiles
var cells := {}         # Vector2i -> char, used to find top edges


func _draw() -> void:
	var t := float(tile)
	for run in runs:
		var r := Rect2(run[0] * t, run[1] * t, run[2] * t, t)
		if run[3] == "=":
			_platform(r)
		else:
			for i in run[2]:
				_ground(Vector2i(run[0] + i, run[1]), Rect2(r.position + Vector2(i * t, 0), Vector2(t, t)))


func _platform(r: Rect2) -> void:
	# Dirt island with a rounded bottom
	var dirt := StyleBoxFlat.new()
	dirt.bg_color = Color("a0623a")
	dirt.corner_radius_bottom_left = 14
	dirt.corner_radius_bottom_right = 14
	dirt.anti_aliasing = true
	draw_style_box(dirt, Rect2(r.position + Vector2(2, 6), r.size + Vector2(-4, 4)))
	# Little hanging roots
	var n := int(r.size.x / 24.0)
	for i in n:
		var x := r.position.x + 12 + i * 24 + (i * 7 % 5)
		draw_line(Vector2(x, r.end.y + 2), Vector2(x + 2, r.end.y + 8 + (i % 3) * 3), Color("7d4527"), 2.0, true)
	# Grass cap
	var grass := StyleBoxFlat.new()
	grass.bg_color = Color("58c742")
	grass.set_corner_radius_all(6)
	grass.border_color = Color("3d9a2e")
	grass.border_width_bottom = 3
	grass.anti_aliasing = true
	draw_style_box(grass, Rect2(r.position + Vector2(-3, -2), Vector2(r.size.x + 6, 14)))
	# Tufts
	for i in int(r.size.x / 10.0):
		var x := r.position.x + 3 + i * 10
		draw_line(Vector2(x, r.position.y - 1), Vector2(x + 2, r.position.y - 5), Color("58c742"), 2.0, true)


func _ground(cell: Vector2i, r: Rect2) -> void:
	draw_rect(r, Color("a0623a"))
	var h := absi(hash(cell))
	for i in 3:
		draw_rect(Rect2(r.position.x + 4 + ((h >> (i * 5)) % 24), r.position.y + 10 + ((h >> (i * 7 + 3)) % 18), 3, 3), Color("7d4527"))
	if cells.get(cell + Vector2i.UP, "") != "#":
		draw_rect(Rect2(r.position + Vector2(0, -2), Vector2(r.size.x, 11)), Color("58c742"))
		draw_rect(Rect2(r.position + Vector2(0, 9), Vector2(r.size.x, 3)), Color("3d9a2e"))
