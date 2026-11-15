class_name Smooth
## Anti-aliased drawing helpers. The Compatibility renderer has no 2D MSAA, so filled
## polygons get a thin anti-aliased outline in the same color to soften their edges.


static func polygon(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	ci.draw_colored_polygon(pts, color)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_polyline(outline, color, 1.0, true)
