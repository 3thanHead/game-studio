class_name Crosshair
extends Control
## Center-of-screen aiming cursor. Green = the plunger can reach what you're pointing at.

var chicken: Chicken
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(chicken):
		return
	var c := size / 2.0
	var ready_to_stick := chicken.aim_valid and chicken.plunger == null
	var col := Color("7dff7a") if ready_to_stick else Color("e6eaed")
	var r := 13.0 + (sin(_t * 8.0) * 2.5 if ready_to_stick else 0.0)
	draw_arc(c, r, 0, TAU, 32, Color(0, 0, 0, 0.55), 6.0, true)
	draw_arc(c, r, 0, TAU, 32, col, 3.0, true)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * 5, c + d * 9, Color(0, 0, 0, 0.55), 4.0, true)
		draw_line(c + d * 5, c + d * 9, col, 2.0, true)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		var font := get_theme_default_font()
		var msg := "Click to play!"
		var w := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string_outline(font, c + Vector2(-w / 2.0, 70), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 10, Color("3a2a1a"))
		draw_string(font, c + Vector2(-w / 2.0, 70), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
