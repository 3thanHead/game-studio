class_name ChickenModel
extends Node3D
## The chicken's 3D body, built from simple round shapes. Origin is at the feet,
## and the chicken looks toward -Z.

const CHUNK := 1.15  # bigger = thicker chicken!

var target_yaw := 0.0
var squash := Vector3.ONE

var _body: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _gun_pivot: Node3D
var _loaded_cup: Node3D
var _run_t := 0.0
var _bob_t := 0.0


static func mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


static func sphere(parent: Node3D, pos: Vector3, radius: float, color: Color, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 24
	s.rings = 12
	s.material = mat(color)
	mi.mesh = s
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func cylinder(parent: Node3D, pos: Vector3, top_r: float, bottom_r: float, height: float, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = height
	c.radial_segments = 16
	c.material = mat(color)
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat(color)
	mi.mesh = b
	mi.position = pos
	parent.add_child(mi)
	return mi


func _ready() -> void:
	var white := Color("fffaf0")
	var red := Color("e8423b")
	var orange := Color("ffa62b")

	_body = Node3D.new()
	_body.scale = Vector3.ONE * CHUNK
	add_child(_body)

	# Thick round body
	sphere(_body, Vector3(0, 0.58, 0), 0.5, white, Vector3(1.0, 0.95, 1.1))
	sphere(_body, Vector3(0, 0.45, -0.25), 0.32, Color("f3e3c3"), Vector3(1.0, 0.9, 0.8))
	# Tail feathers
	for i in 3:
		var a := -0.5 + i * 0.5
		var t := sphere(_body, Vector3(sin(a) * 0.15, 0.85 + cos(a) * 0.05, 0.5), 0.18, white, Vector3(0.5, 1.2, 0.5))
		t.rotation = Vector3(-0.5, 0, a)
	# Wings
	sphere(_body, Vector3(-0.5, 0.55, 0.05), 0.22, Color("f6eedd"), Vector3(0.4, 0.9, 1.2))
	sphere(_body, Vector3(0.5, 0.55, 0.05), 0.22, Color("f6eedd"), Vector3(0.4, 0.9, 1.2))
	# Comb
	for i in 3:
		sphere(_body, Vector3(0, 1.08 + (0.04 if i == 1 else 0.0), -0.28 + i * 0.14), 0.11, red)
	# Eyes
	for side in [-1.0, 1.0]:
		sphere(_body, Vector3(side * 0.22, 0.82, -0.43), 0.1, Color.WHITE)
		sphere(_body, Vector3(side * 0.24, 0.82, -0.51), 0.05, Color("1d1d1d"))
	# Beak and wattle
	cylinder(_body, Vector3(0, 0.68, -0.6), 0.0, 0.1, 0.24, orange, Vector3(-PI / 2.0, 0, 0))
	sphere(_body, Vector3(0, 0.53, -0.55), 0.07, red, Vector3(1, 1.4, 1))
	# Legs (on hip pivots so they can swing)
	_leg_l = _make_leg(Vector3(-0.18, 0.28, 0), orange)
	_leg_r = _make_leg(Vector3(0.18, 0.28, 0), orange)

	# Plunger gun in the right wing
	_gun_pivot = Node3D.new()
	_gun_pivot.position = Vector3(0.55, 0.6, -0.1) * CHUNK
	add_child(_gun_pivot)
	box(_gun_pivot, Vector3(0, 0, -0.22), Vector3(0.16, 0.16, 0.5), Color("2bb3a3"))
	box(_gun_pivot, Vector3(0, 0.07, -0.22), Vector3(0.17, 0.04, 0.5), Color("5fd6c8"))
	box(_gun_pivot, Vector3(0, -0.13, -0.08), Vector3(0.08, 0.16, 0.08), Color("1f8075"))
	cylinder(_gun_pivot, Vector3(0, 0, -0.48), 0.1, 0.1, 0.06, Color("1f5a54"), Vector3(PI / 2.0, 0, 0))
	_loaded_cup = Node3D.new()
	_gun_pivot.add_child(_loaded_cup)
	cylinder(_loaded_cup, Vector3(0, 0, -0.6), 0.03, 0.03, 0.2, Color("b07a3c"), Vector3(PI / 2.0, 0, 0))
	cylinder(_loaded_cup, Vector3(0, 0, -0.72), 0.16, 0.05, 0.12, Color("e8423b"), Vector3(-PI / 2.0, 0, 0))
	sphere(self, Vector3(0.55, 0.6, -0.1) * CHUNK, 0.13, Color("f6eedd"))  # wing "hand" on the gun


func _make_leg(hip: Vector3, color: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hip
	_body.add_child(pivot)
	cylinder(pivot, Vector3(0, -0.14, 0), 0.04, 0.04, 0.28, color)
	box(pivot, Vector3(0, -0.27, -0.06), Vector3(0.14, 0.04, 0.2), color)
	return pivot


func gun_tip() -> Vector3:
	return _gun_pivot.global_transform * Vector3(0, 0, -0.6)


func aim_at(point: Vector3) -> void:
	var from := _gun_pivot.global_position
	if point.distance_to(from) > 0.1:
		var up := Vector3.UP if absf((point - from).normalized().y) < 0.98 else Vector3.FORWARD
		_gun_pivot.look_at(point, up)


func set_loaded(loaded: bool) -> void:
	_loaded_cup.visible = loaded


func animate(delta: float, on_floor: bool, speed: float, hooked: bool) -> void:
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-14.0 * delta))
	squash = squash.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
	scale = squash
	if on_floor and speed > 0.3:
		_run_t += delta * speed * 2.2
		_leg_l.rotation.x = sin(_run_t) * 0.8
		_leg_r.rotation.x = -sin(_run_t) * 0.8
		_body.position.y = absf(sin(_run_t)) * 0.06  # bouncy waddle
		_body.rotation.z = sin(_run_t) * 0.06
	else:
		var dangle := 0.5 if hooked else 0.25
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, dangle, 0.2)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, dangle * 0.6, 0.2)
		_body.position.y = lerpf(_body.position.y, 0.0, 0.2)
		_body.rotation.z = lerpf(_body.rotation.z, 0.0, 0.2)
