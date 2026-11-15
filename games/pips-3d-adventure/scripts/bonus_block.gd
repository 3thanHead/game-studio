class_name BonusBlock
extends StaticBody3D
## Solid block that releases a coin when hit from below. Origin is at its centre.

const SIZE := 1.0

var used := false
var _t := 0.0
var _visual: Node3D
var _mat: StandardMaterial3D
var _stars: Array[MeshInstance3D] = []


func _ready() -> void:
	collision_layer = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * SIZE
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)

	_visual = Node3D.new()
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color("f7a823")
	_mat.roughness = 0.5
	_mat.emission_enabled = true
	_mat.emission = Color("b8640b")
	Art.part(_visual, Art.box(Vector3.ONE * SIZE), _mat)

	# A star emblem on every face
	var star := Art.star(0.3, 0.13)
	var star_mat := Art.mat(Color("fff6d5"), 0.5)
	var faces := [
		[Vector3.BACK, Vector3.ZERO], [Vector3.FORWARD, Vector3(0, PI, 0)],
		[Vector3.RIGHT, Vector3(0, PI / 2.0, 0)], [Vector3.LEFT, Vector3(0, -PI / 2.0, 0)],
		[Vector3.UP, Vector3(-PI / 2.0, 0, 0)], [Vector3.DOWN, Vector3(PI / 2.0, 0, 0)],
	]
	for f in faces:
		_stars.append(Art.part(_visual, star, star_mat, f[0] * (SIZE / 2.0 + 0.005), f[1]))
	_t = randf() * TAU


func _process(delta: float) -> void:
	if used:
		return
	_t += delta
	_mat.emission_energy_multiplier = 0.35 + 0.25 * sin(_t * 4.0)


func bump() -> void:
	if used:
		return
	used = true
	get_tree().call_group("game", "add_coin")
	Sparkle.spawn(get_parent(), global_position + Vector3.UP * 0.6, true)
	_mat.albedo_color = Color("8a6a4a")
	_mat.emission_enabled = false
	for s in _stars:
		s.visible = false
	var tw := create_tween()
	tw.tween_property(_visual, "position:y", 0.25, 0.07)
	tw.tween_property(_visual, "position:y", 0.0, 0.1)
