class_name TileArt
extends Node2D
## Draws all static level tiles in one pass (collision lives on a separate StaticBody2D).

var tile := 32
var cells := {}  # Vector2i -> String ("#", "B", "-")


func _draw() -> void:
	var t := float(tile)
	for cell: Vector2i in cells:
		var c: String = cells[cell]
		var r := Rect2(cell.x * t, cell.y * t, t, t)
		match c:
			"#":
				_draw_ground(cell, r)
			"B":
				_draw_brick(r)
			"-":
				_draw_plank(cell, r)


func _draw_ground(cell: Vector2i, r: Rect2) -> void:
	draw_rect(r, Color("a0623a"))
	# Dirt speckles (deterministic per cell)
	var h := absi(hash(cell))
	for i in 3:
		var px := r.position.x + 4 + ((h >> (i * 5)) % 24)
		var py := r.position.y + 8 + ((h >> (i * 7 + 3)) % 20)
		draw_rect(Rect2(px, py, 3, 3), Color("7d4527"))
	if cells.get(cell + Vector2i.UP, "") != "#":
		draw_rect(Rect2(r.position, Vector2(r.size.x, 9)), Color("58c742"))
		draw_rect(Rect2(r.position + Vector2(0, 9), Vector2(r.size.x, 3)), Color("3d9a2e"))
		for i in 4:
			draw_rect(Rect2(r.position.x + i * 8 + 2, r.position.y - 3, 3, 4), Color("58c742"))


func _draw_brick(r: Rect2) -> void:
	draw_rect(r, Color("5e2b14"))
	var b := Color("c4562a")
	var hh := r.size.y / 2.0
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, hh - 2)), b)
	draw_rect(Rect2(r.position + Vector2(1, hh + 1), Vector2(r.size.x / 2.0 - 2, hh - 2)), b)
	draw_rect(Rect2(r.position + Vector2(r.size.x / 2.0 + 1, hh + 1), Vector2(r.size.x / 2.0 - 2, hh - 2)), b)
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 3)), Color("e07a4a"))


func _draw_plank(cell: Vector2i, r: Rect2) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, 10)), Color("b07a3c"))
	draw_rect(Rect2(r.position + Vector2(0, 7), Vector2(r.size.x, 3)), Color("7a4f22"))
	if cells.get(cell + Vector2i.LEFT, "") != "-":
		draw_rect(Rect2(r.position + Vector2(4, 10), Vector2(3, 10)), Color("7a4f22"))
	if cells.get(cell + Vector2i.RIGHT, "") != "-":
		draw_rect(Rect2(r.position + Vector2(r.size.x - 7, 10), Vector2(3, 10)), Color("7a4f22"))
