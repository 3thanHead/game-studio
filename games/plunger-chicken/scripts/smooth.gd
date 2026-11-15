class_name Smooth
## Anti-aliased drawing helpers for the Compatibility renderer (which has no 2D MSAA).


static func polygon(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	ci.draw_colored_polygon(pts, color)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_polyline(outline, color, 1.0, true)


static func ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	var n := clampi(int((rx + ry) * 1.2), 12, 48)
	for i in n:
		var a := TAU * i / n
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	polygon(ci, pts, color)
