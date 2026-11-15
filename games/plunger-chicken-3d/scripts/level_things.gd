class_name LevelThings
## Builders for everything in the level: islands, rings, corn, flags, signs and the nest.

const GRASS := Color("58c742")
const DIRT := Color("a0623a")
const DIRT_DARK := Color("7d4527")


## A floating grassy island. `center` and `size` describe the solid box you stand on.
static func island(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	ChickenModel.box(body, Vector3.ZERO, size - Vector3(0.1, 0, 0.1), DIRT)
	ChickenModel.box(body, Vector3(0, size.y / 2.0 - 0.1, 0), Vector3(size.x + 0.15, 0.25, size.z + 0.15), GRASS)
	# Rocky cone hanging underneath, so it looks like a floating island
	var belly := minf(size.x, size.z) * 0.35 + 0.8
	var cone := ChickenModel.cylinder(body, Vector3(0, -size.y / 2.0 - belly / 2.0 + 0.01, 0), 0.5, 0.1, 1.0, DIRT_DARK)
	cone.scale = Vector3(size.x * 0.96, belly, size.z * 0.96)
	parent.add_child(body)
	return body


static func sign_post(parent: Node3D, at: Vector3, text: String) -> void:
	var root := Node3D.new()
	root.position = at
	ChickenModel.cylinder(root, Vector3(0, 0.6, 0), 0.06, 0.06, 1.2, Color("8a5a2b"))
	ChickenModel.box(root, Vector3(0, 1.25, 0), Vector3(0.9, 0.5, 0.08), Color("c08a52"))
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.2, 0)
	label.pixel_size = 0.004
	label.font_size = 56
	label.outline_size = 18
	label.modulate = Color("4a2c14")
	label.outline_modulate = Color("fff3d6")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = 620
	root.add_child(label)
	parent.add_child(root)


class HookRing:
	extends StaticBody3D
	## A glowing ring the plunger sticks to. The chicken flies right through it.
	var _t := 0.0
	var _mat: StandardMaterial3D

	func _ready() -> void:
		collision_layer = 4  # only the plunger and aim rays look at this layer
		collision_mask = 0
		var shape := SphereShape3D.new()
		shape.radius = 1.0
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.65
		torus.outer_radius = 0.95
		_mat = ChickenModel.mat(Color("ffcf3a"), 0.8)
		torus.material = _mat
		ring.mesh = torus
		ring.rotation.x = PI / 2.0
		add_child(ring)
		var light := OmniLight3D.new()
		light.light_color = Color("ffe08a")
		light.omni_range = 4.0
		light.light_energy = 0.8
		add_child(light)
		_t = randf() * TAU

	func _process(delta: float) -> void:
		_t += delta
		rotation.y += delta * 0.8
		_mat.emission_energy_multiplier = 0.6 + 0.5 * sin(_t * 3.0)


class Corn:
	extends Area3D
	## A tasty corn cob to collect.
	var _t := 0.0
	var _art: Node3D

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		var shape := SphereShape3D.new()
		shape.radius = 0.7
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)
		_art = Node3D.new()
		add_child(_art)
		ChickenModel.sphere(_art, Vector3.ZERO, 0.17, Color("ffd23f"), Vector3(1, 1.9, 1))
		for side in [-1.0, 1.0]:
			var leaf := ChickenModel.sphere(_art, Vector3(side * 0.12, -0.15, 0), 0.12, Color("6cbf45"), Vector3(0.5, 2.0, 0.5))
			leaf.rotation.z = side * 0.5
		_t = position.x + position.z
		body_entered.connect(_on_body_entered)

	func _process(delta: float) -> void:
		_t += delta
		_art.rotation.y += delta * 2.5
		_art.position.y = sin(_t * 2.5) * 0.12

	func _on_body_entered(body: Node) -> void:
		if body is Chicken:
			get_tree().call_group("game", "collect_corn")
			Puff.burst(get_parent(), global_position, 10, 3.0, [Color("ffd23f"), Color("fff3b0"), Color("7cc44f")])
			queue_free()


class Checkpoint:
	extends Area3D
	## Touch it and this is where you come back after a fall. Origin is on the ground.
	var active := false
	var _flag: MeshInstance3D
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.0, 3.0, 2.0)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(0, 1.5, 0)
		add_child(col)
		ChickenModel.cylinder(self, Vector3(0, 1.3, 0), 0.06, 0.06, 2.6, Color("6b4a2f"))
		_flag = ChickenModel.box(self, Vector3(0.45, 2.3, 0), Vector3(0.9, 0.55, 0.05), Color("9aa4ab"))
		body_entered.connect(_on_body_entered)

	func _process(delta: float) -> void:
		_t += delta
		if active:
			_flag.rotation.y = sin(_t * 5.0) * 0.25

	func _on_body_entered(body: Node) -> void:
		if body is Chicken and not active:
			active = true
			_flag.mesh.material = ChickenModel.mat(Color("e8423b"))
			get_tree().call_group("game", "reach_checkpoint", self)
			Puff.burst(get_parent(), global_position + Vector3(0, 2.3, 0), 20, 5.0,
					[Color("e8423b"), Color("ffd23f"), Color("2bb3a3"), Color("ffffff")])


class Nest:
	extends Area3D
	## The goal: a cozy nest with a golden egg. Origin is on the ground.
	var _egg: Node3D
	var _t := 0.0
	var _done := false

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		var shape := CylinderShape3D.new()
		shape.radius = 1.3
		shape.height = 2.0
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(0, 1, 0)
		add_child(col)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.55
		torus.outer_radius = 1.15
		torus.material = ChickenModel.mat(Color("8a5a2b"))
		ring.mesh = torus
		ring.scale = Vector3(1, 1.6, 1)
		ring.position = Vector3(0, 0.25, 0)
		add_child(ring)
		ChickenModel.sphere(self, Vector3(0, 0.15, 0), 0.75, Color("a5743a"), Vector3(1, 0.25, 1))
		_egg = Node3D.new()
		add_child(_egg)
		var egg := ChickenModel.sphere(_egg, Vector3.ZERO, 0.42, Color("ffcf3a"), Vector3(1, 1.35, 1))
		egg.mesh.material = ChickenModel.mat(Color("ffcf3a"), 0.6)
		var light := OmniLight3D.new()
		light.light_color = Color("ffd76a")
		light.omni_range = 6.0
		light.light_energy = 1.5
		_egg.add_child(light)
		body_entered.connect(_on_body_entered)

	func _process(delta: float) -> void:
		_t += delta
		_egg.position.y = 0.9 + sin(_t * 2.0) * 0.12
		_egg.rotation.y += delta * 1.5

	func _on_body_entered(body: Node) -> void:
		if body is Chicken and not _done:
			_done = true
			get_tree().call_group("game", "win")
			for i in 3:
				Puff.burst(get_parent(), global_position + Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)), 40, 9.0,
						[Color("e8423b"), Color("ffd23f"), Color("2bb3a3"), Color("8e44d9"), Color("ffffff")])
