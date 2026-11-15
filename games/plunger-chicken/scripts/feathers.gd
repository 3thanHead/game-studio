class_name Feathers
extends Node2D
## Little puffs of floating feathers (or confetti, if given colors).

const LIFE := 1.1

var colors: Array = [Color("fffaf0")]
var _parts: Array = []
var _t := 0.0


static func burst(parent: Node, at: Vector2, count := 6, speed := 120.0, colors: Array = []) -> void:
	var f := Feathers.new()
	f.position = at
	f.z_index = 5
	if not colors.is_empty():
		f.colors = colors
	for i in count:
		f._parts.append({
			"p": Vector2.ZERO,
			"v": Vector2.from_angle(randf() * TAU) * randf_range(0.4, 1.0) * speed + Vector2(0, -40),
			"r": randf() * TAU,
			"s": randf_range(-6.0, 6.0),
			"c": f.colors[randi() % f.colors.size()],
		})
	parent.add_child(f)


func _process(delta: float) -> void:
	_t += delta
	if _t > LIFE:
		queue_free()
		return
	for p in _parts:
		p["v"] *= 0.94
		p["v"].y += 140.0 * delta
		p["p"] += p["v"] * delta
		p["r"] += p["s"] * delta
	queue_redraw()


func _draw() -> void:
	var alpha := 1.0 - _t / LIFE
	for p in _parts:
		var c: Color = p["c"]
		c.a = alpha
		Smooth.ellipse(self, p["p"], 5.0, 2.2, c, p["r"] + sin(_t * 6.0) * 0.4)
