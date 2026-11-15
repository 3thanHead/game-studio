class_name CloudSea
extends Node2D
## A fluffy sea of clouds along the bottom of the level, so it's clear the platforms
## float in the sky. Fall in and you go "poof" back to the last checkpoint.

var width := 4000.0
var top := 600.0
var _t := 0.0


func _ready() -> void:
	z_index = 4  # in front of the chicken, so falling in looks like sinking into the clouds


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var back := Color(0.93, 0.96, 1.0, 0.85)
	var front := Color(1, 1, 1, 0.95)
	draw_rect(Rect2(-200, top + 40, width + 400, 600), front)
	var x := -200.0
	var i := 0
	while x < width + 200:
		var bob := sin(_t * 1.2 + i * 0.9) * 4.0
		draw_circle(Vector2(x + 30, top + 30 + bob), 34, back, true, -1.0, true)
		draw_circle(Vector2(x, top + 48 - bob), 30, front, true, -1.0, true)
		x += 56.0
		i += 1
