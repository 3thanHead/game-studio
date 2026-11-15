class_name HelpSign
extends Node2D
## A wooden signpost with a tip written on it. Origin is on the ground.

var text := ""
var _board: PanelContainer


func _ready() -> void:
	var board := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff3d6")
	style.border_color = Color("8a5a2b")
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	board.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(180, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("4a2c14"))
	board.add_child(label)
	add_child(board)
	_board = board


func _process(_delta: float) -> void:
	# Keep the board centered on top of the post (its size is only known after layout).
	_board.position = Vector2(-_board.size.x / 2.0, -_board.size.y - 34)


func _draw() -> void:
	draw_rect(Rect2(-3, -36, 6, 36), Color("8a5a2b"))
