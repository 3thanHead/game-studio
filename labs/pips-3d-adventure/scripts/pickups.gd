class_name Coin
extends Area3D
## Spinning, bobbing collectible.

var _t := 0.0
var _visual: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)

	_visual = Node3D.new()
	add_child(_visual)
	Art.part(_visual, Art.cyl(0.3, 0.3, 0.08), Art.mat(Color("ffd23f"), 0.25, 0.7, 0.25), Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
	Art.part(_visual, Art.box(Vector3(0.07, 0.3, 0.1)), Art.mat(Color("fff3b0"), 0.3))
	_t = position.x * 0.3 + position.z * 0.2
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	_visual.rotation.y = _t * 3.0
	_visual.position.y = sin(_t * 2.0) * 0.08


func _on_body_entered(body: Node) -> void:
	if body is Player and not body.dead:
		get_tree().call_group("game", "add_coin")
		Sparkle.spawn(get_parent(), global_position)
		queue_free()
