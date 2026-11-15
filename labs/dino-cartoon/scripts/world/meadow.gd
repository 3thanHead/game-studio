extends Node2D
## Procedural parallax meadow drawn in the same flat cartoon style as the dino (flat fills,
## bold outlines). Layers scroll at different rates against the camera.

@export var camera_path: NodePath
@export var ground_y := 0.0

const OUTLINE := Color(0.08, 0.08, 0.08)
const LAYERS := [
	# [parallax factor, base height above ground, bump amplitude, wavelength, fill colour]
	[0.15, 300.0, 70.0, 900.0, Color("#a9d7a0")],
	[0.35, 190.0, 55.0, 620.0, Color("#86c27a")],
	[0.6, 95.0, 35.0, 420.0, Color("#6db35f")],
]

var _cam: Camera2D


func _ready() -> void:
	_cam = get_node_or_null(camera_path)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	var cx := _cam.get_screen_center_position().x if _cam else 0.0
	var cy := _cam.get_screen_center_position().y if _cam else 0.0
	var left := cx - view.x * 0.5 - 40.0
	var right := cx + view.x * 0.5 + 40.0
	var top := cy - view.y * 0.5 - 40.0
	var bottom := cy + view.y * 0.5 + 40.0

	# Sky: two flat bands.
	draw_rect(Rect2(left, top, right - left, bottom - top), Color("#bfe6f5"))
	draw_rect(Rect2(left, ground_y - 420.0, right - left, 420.0), Color("#d8f0f2"))
	_draw_sun(Vector2(cx * 0.95 + 360.0, ground_y - 470.0))
	for i in 3:
		_draw_cloud(Vector2(_wrap(i * 700.0 + 200.0 - cx * 0.08, cx, 2100.0), ground_y - 520.0 + i * 45.0), 1.0 - i * 0.15)

	for layer in LAYERS:
		_draw_hills(layer, left, right, bottom, cx)

	# Ground strip with grass tufts and pebbles (moves 1:1 with the world).
	draw_rect(Rect2(left, ground_y, right - left, bottom - ground_y), Color("#8ccf5e"))
	draw_rect(Rect2(left, ground_y + 26.0, right - left, bottom - ground_y), Color("#c9a46b"))
	draw_line(Vector2(left, ground_y + 26.0), Vector2(right, ground_y + 26.0), OUTLINE, 3.0)
	draw_line(Vector2(left, ground_y), Vector2(right, ground_y), OUTLINE, 4.0)
	var step := 90.0
	var x := floorf(left / step) * step
	while x < right:
		var h := _hash(x)
		var tx := x + h * 50.0
		_draw_tuft(Vector2(tx, ground_y + 2.0), 0.7 + h * 0.6)
		if h > 0.7:
			draw_circle(Vector2(tx + 30.0, ground_y + 50.0 + h * 20.0), 6.0, Color("#a98a5b"))
		x += step


func _draw_hills(layer: Array, left: float, right: float, bottom: float, cx: float) -> void:
	var f: float = layer[0]
	var base: float = layer[1]
	var amp: float = layer[2]
	var wl: float = layer[3]
	var col: Color = layer[4]
	var shift := cx * (1.0 - f)          # this layer lags the camera
	var pts := PackedVector2Array()
	var x := left
	while x <= right + 20.0:
		var wx := x - shift
		var y := ground_y - base - amp * (0.6 * sin(wx / wl * TAU) + 0.4 * sin(wx / (wl * 0.47) * TAU + 1.3))
		pts.append(Vector2(x, y))
		x += 20.0
	var outline := pts.duplicate()
	pts.append(Vector2(right + 20.0, bottom))
	pts.append(Vector2(left, bottom))
	draw_colored_polygon(pts, col)
	draw_polyline(outline, OUTLINE, 3.0, true)


func _draw_tuft(p: Vector2, s: float) -> void:
	var col := Color("#5fa046")
	for k in 3:
		var a := -0.5 + k * 0.5
		var tip := p + Vector2(sin(a) * 14.0, -18.0 - 6.0 * float(k == 1)) * s
		var blade := PackedVector2Array([p + Vector2(-4.0 + k * 4.0, 0) * s, tip, p + Vector2(2.0 + k * 4.0, 0) * s])
		draw_colored_polygon(blade, col)
		draw_polyline(blade, OUTLINE, 2.0, true)


func _draw_sun(p: Vector2) -> void:
	draw_circle(p, 56.0, Color("#ffe27a"))
	draw_arc(p, 56.0, 0.0, TAU, 48, OUTLINE, 3.0, true)


func _draw_cloud(p: Vector2, s: float) -> void:
	var col := Color("#ffffff")
	var blobs := [[Vector2(-50, 0), 34.0], [Vector2(0, -18), 44.0], [Vector2(50, 0), 32.0], [Vector2(0, 8), 36.0]]
	for b in blobs:
		draw_arc(p + b[0] * s, (b[1] + 2.5) * s, 0.0, TAU, 32, OUTLINE, 5.0, true)
	for b in blobs:
		draw_circle(p + b[0] * s, b[1] * s, col)


func _wrap(x: float, centre: float, span: float) -> float:
	return centre - span * 0.5 + fposmod(x - (centre - span * 0.5), span)


func _hash(x: float) -> float:
	return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)
